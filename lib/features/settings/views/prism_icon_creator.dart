import 'package:prism_plurality/shared/widgets/prism_reveal.dart';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show compute, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/core/app_icon/app_icon.dart';
import 'package:prism_plurality/core/app_icon/favicon.dart';
import 'package:prism_plurality/core/app_icon/icon_art.dart';
import 'package:prism_plurality/core/app_icon/icon_catalog.dart';
import 'package:prism_plurality/core/app_icon/icon_scenes.dart';
import 'package:prism_plurality/features/experiences/color_sheet.dart';
import 'package:prism_plurality/features/settings/views/app_icon_gallery.dart'
    show IconArtView, iconChangedMessage, iconMasks;
import 'package:prism_plurality/features/settings/views/app_icon_maker.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/utils/prism_image_picker.dart';
import 'package:prism_plurality/shared/widgets/prism_section.dart';

/// Opens the Prism Icon Creator, optionally starting from [start]
/// (a built-in icon's design, whose id is [startId]).
Future<void> showPrismIconCreator(
  BuildContext context, {
  IconArt? start,
  String? startId,
}) => PrismSheet.showFullScreen(
  context: context,
  builder: (ctx, scroll) =>
      _Creator(scroll: scroll, start: start, startId: startId),
);

// ── Names ──────────────────────────────────────────────────────────────

const _sceneNames = <String, (String, String)>{
  'christmas': ('Snowy night', 'Noche nevada'),
  'halloween': ('Spooky moon', 'Luna tenebrosa'),
  'harvest': ('Harvest', 'Cosecha'),
  'fireworks': ('Fireworks', 'Fuegos artificiales'),
  'hearts': ('Hearts', 'Corazones'),
  'meadow': ('Spring meadow', 'Pradera'),
  'lanterns': ('Red lanterns', 'Faroles rojos'),
  'diyas': ('Festival of lights', 'Festival de luces'),
  'powder': ('Colour powder', 'Polvo de colores'),
  'crescent': ('Crescent night', 'Noche creciente'),
  'eidfitr': ('Festive arch', 'Arco festivo'),
  'eidadha': ('Desert dunes', 'Dunas'),
  'candles': ('Candlelight', 'Velas'),
  'kinara': ('Kinara', 'Kinara'),
  'muertos': ('Papel picado', 'Papel picado'),
  'carnival': ('Carnival', 'Carnaval'),
  'clover': ('Clover field', 'Tréboles'),
  'pride': ('Flag stripes', 'Franjas'),
  'koinobori': ('Carp streamers', 'Koinobori'),
  'earth': ('Earth', 'Tierra'),
  'blossom': ('Cherry blossom', 'Cerezo'),
  'beach': ('Beach', 'Playa'),
  'snowpeaks': ('Snowy peaks', 'Cumbres nevadas'),
  'rain': ('Rainy day', 'Día lluvioso'),
  'midautumn': ('Full moon', 'Luna llena'),
  'seollal': ('Hanok morning', 'Mañana hanok'),
};

const _bgNames = <String, (String, String)>{
  'linear': ('Gradient', 'Degradado'),
  'radial': ('Glow', 'Resplandor'),
  'starfield': ('Stars', 'Estrellas'),
  'nebula': ('Nebula', 'Nebulosa'),
  'aurora': ('Aurora', 'Aurora'),
  'waves': ('Waves', 'Olas'),
  'clouds': ('Clouds', 'Nubes'),
  'forest': ('Forest', 'Bosque'),
  'rain': ('Rain', 'Lluvia'),
  'stained': ('Stained glass', 'Vitral'),
  'knit': ('Knit', 'Punto'),
  'watercolor': ('Watercolour', 'Acuarela'),
  'sunburst': ('Sunburst', 'Rayos'),
  'bokeh': ('Bokeh', 'Bokeh'),
};

/// A friendly name for a decoration id ('lightsWarm' → 'Lights warm').
String _trimName(String id) {
  const named = {
    'snowcap': 'Snow cap',
    'flowerCrown': 'Flower crown',
    'partyHat': 'Party hat',
    'partyHatPink': 'Pink party hat',
    'witchHat': 'Witch hat',
    'topHat': 'Top hat',
    'lightsWarm': 'Warm lights',
    'lights': 'Fairy lights',
    'goldEdges': 'Gold edges',
    'rainbowEdges': 'Rainbow edges',
    'refraction': 'Rainbow beam',
    'flagBeam': 'Flag beam',
    'starSilver': 'Silver star',
    'heartGold': 'Gold heart',
    'giftGold': 'Gold ribbon',
    'gift': 'Ribbon',
    'ring': 'Planet ring',
    'orbit': 'Orbiting moons',
    'dayNight': 'Day and night',
    'lightBands': 'Light bands',
    'scarfBlue': 'Blue scarf',
    'umbrellaBlue': 'Blue umbrella',
    'flameBlue': 'Blue flame',
    'birdsLight': 'Light birds',
    'dripsPurple': 'Purple drips',
    'leavesGreen': 'Green leaves',
    'maskGold': 'Gold mask',
    'marigoldCrown': 'Marigold crown',
    'starPattern': 'Star pattern',
    'saekdong': 'Rainbow stripes',
    'pouch': 'Lucky pouch',
  };
  final n = named[id];
  if (n != null) return n;
  final s = id.replaceAllMapped(RegExp('([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}');
  return s[0].toUpperCase() + s.substring(1).toLowerCase();
}

/// Decorations drawn behind the Prism (the rest sit on it).
const _behind = {
  'refraction', 'ring', 'orbit', 'companions', 'mirrors', 'threads', 'beam', 'kaleido', 'bridge', 'sun', 'moon',
  'arch', 'fan', 'spider', 'kite', 'umbrella', 'umbrellaBlue', 'birds', 'birdsLight', 'bubbles', 'constellation',
  'flagBeam',
};

/// Parts drawn automatically with another decoration.
const _paired = {'ring': 'ringFront', 'orbit': 'orbitFront'};

/// The decorations offered first (easy mode).
const _popular = [
  'star', 'heart', 'bow', 'flowerCrown', 'partyHat', 'witchHat', 'crescent', 'halo', 'snowcap', 'lights',
  'lightsWarm', 'baubles', 'gift', 'confetti', 'hearts', 'flowers', 'blossoms', 'leaves', 'ring', 'orbit',
  'companions', 'constellation', 'birds', 'bubbles', 'refraction', 'rainbowEdges', 'goldEdges', 'clouds', 'crystals',
  'notes',
];

const _swatches = [
  0xFFFFFFFF, 0xFFFFE9A8, 0xFFFFC2D9, 0xFFC9B6FF, 0xFF9AD0FF, 0xFFB5F2D6, 0xFFFFB627, 0xFFFF6F91, 0xFF8338EC,
  0xFF3A86FF, 0xFF2EC45A, 0xFF16161C,
];

// ── Saved creations ────────────────────────────────────────────────────

class _Saved {
  const _Saved(this.name, this.art);
  final String name;
  final IconArt art;
  Map<String, Object?> toJson() => {'name': name, 'art': art.toJson()};
}

const _savedKey = 'prism.iconCreator.designs';

/// A flag someone made; its colours are all in [id] (see [customFlagId]).
class _CustomFlag {
  const _CustomFlag(this.name, this.id);
  final String name;
  final String id;
  Map<String, Object?> toJson() => {'name': name, 'id': id};
}

const _flagsKey = 'prism.iconCreator.flags';

/// Shrinks a picked picture to a small square JPEG so saved designs and
/// design codes stay light.
Uint8List? _shrinkPhoto(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  final side = math.min(decoded.width, decoded.height);
  var square = img.copyCrop(
    decoded,
    x: (decoded.width - side) ~/ 2,
    y: (decoded.height - side) ~/ 2,
    width: side,
    height: side,
  );
  if (side > 384) square = img.copyResize(square, width: 384, height: 384, interpolation: img.Interpolation.average);
  return Uint8List.fromList(img.encodeJpg(square, quality: 86));
}

/// The design code people can copy and share ("prism-icon:" + base64 JSON).
String iconDesignCode(IconArt a) =>
    'prism-icon:${base64Url.encode(utf8.encode(jsonEncode(a.toJson())))}';

IconArt? iconDesignFromCode(String code) {
  final t = code.trim();
  if (!t.startsWith('prism-icon:')) return null;
  try {
    final j = jsonDecode(utf8.decode(base64Url.decode(t.substring(11))));
    return j is Map ? IconArt.fromJson(j.cast<String, Object?>()) : null;
  } catch (_) {
    return null;
  }
}

/// A random but pleasant design.
IconArt randomIconDesign(math.Random r) {
  final scenes = iconScenes.toList();
  final useFlag = r.nextInt(6) == 0;
  final flag = prideFlags[r.nextInt(prideFlags.length)].id;
  final trims = <String>{};
  final n = r.nextInt(3) + (useFlag ? 0 : 1);
  for (var i = 0; i < n; i++) {
    final t = _popular[r.nextInt(_popular.length)];
    trims.add(t);
    if (_paired[t] != null) trims.add(_paired[t]!);
  }
  final tint = r.nextInt(3) == 0 ? _swatches[r.nextInt(_swatches.length - 1)] : null;
  return IconArt(
    bg: 'linear',
    fg: 'prism',
    c1: 0xFF2B1B5A,
    c2: 0xFF0B0716,
    c3: 0xFFB98CFF,
    scene: useFlag ? 'flag.$flag' : scenes[r.nextInt(scenes.length)],
    v: r.nextInt(5),
    trims: trims.toList(),
    tint: tint,
    glow: r.nextBool() ? _swatches[r.nextInt(_swatches.length - 1)] : null,
    flag: useFlag ? flag : null,
    seed: r.nextInt(999),
  );
}

// ── Creator ────────────────────────────────────────────────────────────

class _Creator extends ConsumerStatefulWidget {
  const _Creator({required this.scroll, this.start, this.startId});
  final ScrollController scroll;
  final IconArt? start;
  final String? startId;
  @override
  ConsumerState<_Creator> createState() => _CreatorState();
}

class _CreatorState extends ConsumerState<_Creator> {
  late IconArt _art;
  final _undo = <IconArt>[];
  final _redo = <IconArt>[];
  bool _advanced = false;
  bool _guide = false;
  String _shape = 'squircle';
  String _templates = 'gallery';
  String _trimQuery = '';
  List<_Saved> _saved = const [];
  List<_CustomFlag> _flags = const [];
  final _rng = math.Random();

  /// The built-in icon this started from, while it's unchanged.
  String? _templateId;
  String? _templateJson;

  @override
  void initState() {
    super.initState();
    _art = widget.start ?? permanentIconDesigns.first.art;
    if (widget.startId != null) _setTemplate(widget.startId!, _art);
    _load();
  }

  void _setTemplate(String id, IconArt a) {
    _templateId = id;
    _templateJson = jsonEncode(a.toJson());
  }

  bool get _isTemplate =>
      _templateId != null && jsonEncode(_art.toJson()) == _templateJson;

  Future<void> _load() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_flagsKey);
      final list = raw == null ? null : jsonDecode(raw);
      if (list is List && mounted) {
        setState(
          () => _flags = [
            for (final j in list)
              if (j is Map && j['id'] is String && prideFlagById(j['id'] as String) != null)
                _CustomFlag('${j['name'] ?? ''}', j['id'] as String),
          ],
        );
      }
    } catch (_) {}
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_savedKey);
      if (raw == null || !mounted) return;
      final list = jsonDecode(raw);
      if (list is! List) return;
      setState(
        () => _saved = [
          for (final j in list)
            if (j is Map && j['art'] is Map)
              _Saved(
                '${j['name'] ?? ''}',
                IconArt.fromJson((j['art'] as Map).cast<String, Object?>()),
              ),
        ],
      );
    } catch (_) {}
  }

  Future<void> _store() async {
    try {
      await (await SharedPreferences.getInstance()).setString(
        _savedKey,
        jsonEncode([for (final d in _saved) d.toJson()]),
      );
    } catch (_) {}
  }

  Future<void> _storeFlags() async {
    try {
      await (await SharedPreferences.getInstance()).setString(
        _flagsKey,
        jsonEncode([for (final f in _flags) f.toJson()]),
      );
    } catch (_) {}
  }

  void _set(IconArt a) {
    setState(() {
      _undo.add(_art);
      if (_undo.length > 60) _undo.removeAt(0);
      _redo.clear();
      _art = a;
    });
  }

  void _toggleTrim(String t) {
    final list = [..._art.trims];
    final pair = _paired[t];
    if (list.contains(t)) {
      list.remove(t);
      if (pair != null) list.remove(pair);
    } else {
      list.add(t);
      if (pair != null) list.add(pair);
    }
    _set(_art.copyWith(trims: list));
  }

  void _moveTrim(String t, int by) {
    final list = [..._art.trims];
    final i = list.indexOf(t);
    final j = i + by;
    if (i < 0 || j < 0 || j >= list.length) return;
    list
      ..removeAt(i)
      ..insert(j, t);
    _set(_art.copyWith(trims: list));
  }

  Future<int?> _pickColor(int? initial, String title) async {
    final c = await showPrismColorPicker(
      context: context,
      initial: Color(initial ?? 0xFFFFFFFF),
      title: title,
    );
    return c?.toARGB32();
  }

  Future<void> _save() async {
    final ctl = TextEditingController(
      text: tr(context, 'My icon ${_saved.length + 1}', 'Mi icono ${_saved.length + 1}'),
    );
    final name = await PrismDialog.show<String>(
      context: context,
      title: tr(context, 'Save design', 'Guardar diseño'),
      builder: (ctx) => PrismTextField(controller: ctl, labelText: tr(ctx, 'Name', 'Nombre')),
      actions: [
        Builder(
          builder: (ctx) => PrismButton(
            label: tr(ctx, 'Save', 'Guardar'),
            tone: PrismButtonTone.filled,
            onPressed: () => Navigator.of(ctx).pop(ctl.text.trim()),
          ),
        ),
      ],
    );
    ctl.dispose();
    if (name == null || !mounted) return;
    setState(() => _saved = [_Saved(name.isEmpty ? 'Icon' : name, _art), ..._saved].take(60).toList());
    await _store();
    if (mounted) PrismToast.show(context, message: tr(context, 'Saved to My creations', 'Guardado en Mis creaciones'));
  }

  Future<void> _export() async {
    final bytes = await renderIconArtPng(_art, 1024);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: 'image/png', name: 'prism-icon.png')],
        fileNameOverrides: ['prism-icon.png'],
      ),
    );
  }

  Future<void> _apply() async {
    if (_isTemplate) {
      final ok = await ref.read(appIconProvider.notifier).select(_templateId!);
      if (mounted) {
        PrismToast.show(
          context,
          message: ok
              ? iconChangedMessage(context)
              : tr(context, 'Couldn\'t change the icon.', 'No se pudo cambiar el icono.'),
        );
      }
      return;
    }
    if (kIsWeb) {
      setFavicon('data:image/png;base64,${base64Encode(await renderIconArtPng(_art, 128))}');
      if (mounted) PrismToast.show(context, message: tr(context, 'Tab icon changed', 'Icono de pestaña cambiado'));
    }
  }

  Future<void> _copyCode() async {
    await Clipboard.setData(ClipboardData(text: iconDesignCode(_art)));
    if (mounted) {
      PrismToast.show(
        context,
        message: tr(context, 'Design code copied. Share it so others can open your design.', 'Código copiado. Compártelo para que otros abran tu diseño.'),
      );
    }
  }

  Future<void> _pasteCode() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final a = iconDesignFromCode(data?.text ?? '');
    if (!mounted) return;
    if (a == null) {
      PrismToast.show(context, message: tr(context, 'No design code on the clipboard', 'No hay un código de diseño en el portapapeles'));
      return;
    }
    _set(a);
  }

  // ── Building blocks ──────────────────────────────────────────────

  Widget _thumb(IconArt a, {required bool selected, required VoidCallback onTap, String? label, double size = 56}) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: selected ? theme.colorScheme.primary : Colors.transparent,
                    width: 2.5,
                  ),
                ),
                child: IconArtView(art: a, size: size, shape: _shape),
              ),
              if (label != null)
                SizedBox(
                  width: size + 8,
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _strip(int count, Widget Function(int) item, {double height = 82}) => SizedBox(
    height: height,
    child: ListView.builder(
      scrollDirection: Axis.horizontal,
      itemCount: count,
      itemBuilder: (_, i) => item(i),
    ),
  );

  Widget _swatchRow(int? value, ValueChanged<int?> onPick, String title, {bool allowNone = true}) {
    final theme = Theme.of(context);
    Widget dot(int? c, {Widget? child}) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: value == c,
        label: c == null ? tr(context, 'None', 'Ninguno') : null,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => onPick(c),
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c == null ? lookFillOf(context, theme.colorScheme.surfaceContainerHighest) : Color(c),
              border: Border.all(
                color: value == c ? theme.colorScheme.primary : theme.colorScheme.outlineVariant,
                width: value == c ? 3 : 1,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          if (allowNone) dot(null, child: const Icon(Icons.block, size: 16)),
          for (final c in _swatches) dot(c),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: PrismIconButton(
              icon: Icons.colorize,
              tooltip: tr(context, 'Any colour', 'Cualquier color'),
              size: 34,
              onPressed: () async {
                final c = await _pickColor(value, title);
                if (c != null) onPick(c);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _slider(String label, double value, double min, double max, ValueChanged<double> onEnd, {String Function(double)? show}) {
    final theme = Theme.of(context);
    return Row(
      children: [
        SizedBox(width: 92, child: Text(label, style: theme.textTheme.bodySmall)),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            label: show?.call(value),
            divisions: 40,
            onChanged: (v) => setState(() => _art = _sliderPreview(label, v)),
            onChangeStart: (_) => _undo.add(_art),
            onChangeEnd: (v) {
              _redo.clear();
              onEnd(v);
            },
          ),
        ),
      ],
    );
  }

  // Sliders preview live without filling the undo history on every tick.
  IconArt _sliderPreview(String label, double v) => _sliderSetters[label]?.call(_art, v) ?? _art;
  final Map<String, IconArt Function(IconArt, double)> _sliderSetters = {};

  Widget _artSlider(String label, double value, double min, double max, IconArt Function(IconArt, double) apply) {
    _sliderSetters[label] = apply;
    return _slider(label, value, min, max, (v) => setState(() => _art = apply(_art, v)));
  }

  String get _sceneKey {
    final s = _art.scene;
    if (s == null) return 'pattern';
    if (s.startsWith('flag.')) return 'flag';
    return s;
  }

  // ── Sections ─────────────────────────────────────────────────────

  Widget _preview() {
    final theme = Theme.of(context);
    return Column(
      children: [
        Center(
          child: Stack(
            alignment: Alignment.center,
            children: [
              Semantics(
                image: true,
                label: tr(context, 'Icon preview', 'Vista previa del icono'),
                child: IconArtView(art: _art, size: 200, shape: _shape),
              ),
              if (_guide)
                IgnorePointer(
                  child: Container(
                    width: 200,
                    height: 200,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white.withValues(alpha: 0.9), width: 1.5),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        // A pretend home screen: the design among other apps, in each shape.
        Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(colors: [Color(0xFF3A2A6E), Color(0xFF14324A)]),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final m in iconMasks)
                Semantics(
                  button: true,
                  selected: _shape == m.$1,
                  label: m.$2,
                  child: GestureDetector(
                    onTap: () => setState(() => _shape = m.$1),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _shape == m.$1 ? Colors.white : Colors.transparent,
                              width: 2,
                            ),
                          ),
                          child: IconArtView(art: _art, size: 44, shape: m.$1),
                        ),
                        const SizedBox(height: 4),
                        const Text('Prism', style: TextStyle(color: Colors.white, fontSize: 11)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 4,
          children: [
            PrismIconButton(
              icon: Icons.undo,
              tooltip: tr(context, 'Undo', 'Deshacer'),
              enabled: _undo.isNotEmpty,
              onPressed: () => setState(() {
                _redo.add(_art);
                _art = _undo.removeLast();
              }),
            ),
            PrismIconButton(
              icon: Icons.redo,
              tooltip: tr(context, 'Redo', 'Rehacer'),
              enabled: _redo.isNotEmpty,
              onPressed: () => setState(() {
                _undo.add(_art);
                _art = _redo.removeLast();
              }),
            ),
            PrismIconButton(
              icon: Icons.casino_outlined,
              tooltip: tr(context, 'Surprise me', 'Sorpréndeme'),
              onPressed: () => _set(randomIconDesign(_rng)),
            ),
            PrismIconButton(
              icon: _guide ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              tooltip: tr(context, 'Show the always-visible area', 'Mostrar el área siempre visible'),
              onPressed: () => setState(() => _guide = !_guide),
            ),
            PrismIconButton(
              icon: Icons.copy_all_outlined,
              tooltip: tr(context, 'Copy design code', 'Copiar código'),
              onPressed: _copyCode,
            ),
            PrismIconButton(
              icon: Icons.content_paste_go,
              tooltip: tr(context, 'Open a design code', 'Abrir un código'),
              onPressed: _pasteCode,
            ),
          ],
        ),
        const SizedBox(height: 4),
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: false, label: Text(tr(context, 'Easy', 'Fácil')), icon: const Icon(Icons.auto_awesome)),
            ButtonSegment(value: true, label: Text(tr(context, 'Advanced', 'Avanzado')), icon: const Icon(Icons.tune)),
          ],
          selected: {_advanced},
          onSelectionChanged: (v) => setState(() => _advanced = v.first),
        ),
        PrismReveal(open: _guide, child: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              tr(context, 'Inside the circle shows on every launcher shape.', 'Lo que está dentro del círculo se ve en cualquier forma.'),
              style: theme.textTheme.bodySmall,
            ),
          )),
      ],
    );
  }

  Widget _templatesSection() {
    final es = Localizations.localeOf(context).languageCode == 'es';
    final groups = <(String, String)>[
      ('gallery', tr(context, 'Gallery', 'Galería')),
      ('plural', tr(context, 'Plurality', 'Pluralidad')),
      ('flags', tr(context, 'Flags', 'Banderas')),
      ('seasonal', tr(context, 'Seasonal', 'Temporada')),
    ];
    final List<IconDesign> list = switch (_templates) {
      'plural' => pluralIconDesigns,
      'flags' => prideFlagIconDesigns,
      'seasonal' => allSeasonalIconDesigns,
      _ => permanentIconDesigns,
    };
    return PrismSection(
      title: tr(context, 'Start from an icon', 'Empieza con un icono'),
      description: tr(context, 'Pick any built-in icon, then change anything.', 'Elige un icono y cambia lo que quieras.'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            children: [
              for (final g in groups)
                PrismChip(label: g.$2, selected: _templates == g.$1, onTap: () => setState(() => _templates = g.$1)),
            ],
          ),
          const SizedBox(height: 8),
          _strip(
            list.length,
            (i) => _thumb(
              list[i].art,
              selected: _templateId == list[i].id,
              label: es ? list[i].es : list[i].en,
              onTap: () {
                _set(list[i].art);
                setState(() => _setTemplate(list[i].id, list[i].art));
              },
            ),
            height: 96,
          ),
        ],
      ),
    );
  }

  Widget _sceneSection() {
    final es = Localizations.localeOf(context).languageCode == 'es';
    final scenes = iconScenes.toList();
    final key = _sceneKey;
    final flag = _art.flag ?? (key == 'flag' ? _art.scene!.substring(5) : 'rainbow');
    return PrismSection(
      title: tr(context, 'Scene', 'Escena'),
      description: tr(context, 'The drawn background behind the Prism.', 'El fondo dibujado detrás del Prism.'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _strip(
            scenes.length + 2,
            (i) {
              if (i == 0) {
                return _thumb(
                  _art.copyWith(scene: 'flag.$flag'),
                  selected: key == 'flag',
                  label: tr(context, 'Pride parade', 'Desfile'),
                  onTap: () => _set(_art.copyWith(scene: 'flag.$flag')),
                );
              }
              if (i == 1) {
                return _thumb(
                  _art.copyWith(scene: null),
                  selected: key == 'pattern',
                  label: tr(context, 'Pattern', 'Patrón'),
                  onTap: () => _set(_art.copyWith(scene: null)),
                );
              }
              final sc = scenes[i - 2];
              final n = _sceneNames[sc];
              return _thumb(
                _art.copyWith(scene: sc),
                selected: key == sc,
                label: n == null ? _trimName(sc) : (es ? n.$2 : n.$1),
                onTap: () => _set(_art.copyWith(scene: sc)),
              );
            },
            height: 96,
          ),
          if (key != 'pattern') ...[
            const SizedBox(height: 8),
            Text(tr(context, 'Version', 'Versión'), style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 4),
            _strip(
              5,
              (v) => _thumb(
                _art.copyWith(v: v),
                selected: _art.v % 5 == v,
                label: '${v + 1}',
                size: 48,
                onTap: () => _set(_art.copyWith(v: v)),
              ),
              height: 76,
            ),
          ],
        ],
      ),
    );
  }

  Widget _decorSection() {
    final theme = Theme.of(context);
    final shown = _advanced
        ? [
            for (final t in iconTrims)
              if (!_paired.values.contains(t) &&
                  (_trimQuery.isEmpty || _trimName(t).toLowerCase().contains(_trimQuery.toLowerCase())))
                t,
          ]
        : [for (final t in _popular) if (iconTrims.contains(t)) t];
    Widget chips(Iterable<String> ts) => Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final t in ts)
          PrismChip(
            label: _trimName(t),
            selected: _art.trims.contains(t),
            onTap: () => _toggleTrim(t),
          ),
      ],
    );
    final picked = [for (final t in _art.trims) if (!_paired.values.contains(t)) t];
    return PrismSection(
      title: tr(context, 'Decorations', 'Decoraciones'),
      description: tr(
        context,
        'Drawn on and around the Prism. Combine as many as you like.',
        'Dibujadas sobre y alrededor del Prism. Combina las que quieras.',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_advanced) ...[
            PrismTextField(
              hintText: tr(context, 'Search ${shown.length} decorations', 'Buscar decoraciones'),
              prefixIcon: const Icon(Icons.search),
              onChanged: (v) => setState(() => _trimQuery = v),
            ),
            const SizedBox(height: 8),
            Text(tr(context, 'Behind the Prism', 'Detrás del Prism'), style: theme.textTheme.labelMedium),
            const SizedBox(height: 4),
            chips(shown.where(_behind.contains)),
            const SizedBox(height: 10),
            Text(tr(context, 'On the Prism', 'Sobre el Prism'), style: theme.textTheme.labelMedium),
            const SizedBox(height: 4),
            chips(shown.where((t) => !_behind.contains(t))),
          ] else
            chips(shown),
          if (_advanced && picked.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(tr(context, 'Layers (later ones draw on top)', 'Capas (las últimas van encima)'), style: theme.textTheme.labelMedium),
            for (final t in picked)
              Row(
                children: [
                  Expanded(child: Text(_trimName(t))),
                  PrismIconButton(icon: Icons.arrow_upward, size: 32, tooltip: tr(context, 'Earlier', 'Antes'), onPressed: () => _moveTrim(t, -1)),
                  PrismIconButton(icon: Icons.arrow_downward, size: 32, tooltip: tr(context, 'Later', 'Después'), onPressed: () => _moveTrim(t, 1)),
                  PrismIconButton(icon: Icons.close, size: 32, tooltip: tr(context, 'Remove', 'Quitar'), onPressed: () => _toggleTrim(t)),
                ],
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => _set(_art.copyWith(trims: const [])),
                child: Text(tr(context, 'Remove all decorations', 'Quitar todas')),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _prismSection() {
    final theme = Theme.of(context);
    const styles = [
      ('color', 'Natural', 'Natural'),
      ('glass', 'Clear glass', 'Cristal'),
      ('tint', 'Tinted', 'Teñido'),
      ('outline', 'Outline', 'Contorno'),
      ('black', 'Solid black', 'Negro'),
      ('pixel', 'Pixel', 'Píxel'),
    ];
    final es = Localizations.localeOf(context).languageCode == 'es';
    return PrismSection(
      title: tr(context, 'The Prism', 'El Prism'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr(context, 'Glass colour', 'Color del cristal'), style: theme.textTheme.labelMedium),
          const SizedBox(height: 4),
          _swatchRow(_art.tint, (c) => _set(_art.copyWith(tint: c)), tr(context, 'Glass colour', 'Color del cristal')),
          const SizedBox(height: 10),
          Text(tr(context, 'Glow behind', 'Brillo detrás'), style: theme.textTheme.labelMedium),
          const SizedBox(height: 4),
          _swatchRow(_art.glow, (c) => _set(_art.copyWith(glow: c)), tr(context, 'Glow', 'Brillo')),
          PrismReveal(open: _advanced, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(height: 10),
            Text(tr(context, 'Style', 'Estilo'), style: theme.textTheme.labelMedium),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final st in styles)
                  PrismChip(
                    label: es ? st.$3 : st.$2,
                    selected: _art.logo == st.$1 || (st.$1 == 'color' && !styles.any((x) => x.$1 == _art.logo)),
                    onTap: () => _set(_art.copyWith(logo: st.$1)),
                  ),
              ],
            ),
            if (_art.logo == 'tint' || _art.logo == 'outline') ...[
              const SizedBox(height: 8),
              Text(tr(context, 'Style colour', 'Color del estilo'), style: theme.textTheme.labelMedium),
              const SizedBox(height: 4),
              _swatchRow(_art.c3, (c) => _set(_art.copyWith(c3: c)), tr(context, 'Style colour', 'Color del estilo'), allowNone: false),
            ],
            const SizedBox(height: 6),
            _artSlider(tr(context, 'Size', 'Tamaño'), _art.pScale, 0.3, 0.8, (a, v) => a.copyWith(pScale: v)),
            _artSlider(tr(context, 'Left–right', 'Izq.–der.'), _art.pX, 0.3, 0.7, (a, v) => a.copyWith(pX: v)),
            _artSlider(tr(context, 'Up–down', 'Arriba–abajo'), _art.pY, 0.35, 0.7, (a, v) => a.copyWith(pY: v)),
            TextButton(
              onPressed: () => _set(_art.copyWith(pScale: 0.56, pX: 0.5, pY: 0.535)),
              child: Text(tr(context, 'Centre the Prism', 'Centrar el Prism')),
            ),
          ])),
        ],
      ),
    );
  }

  void _pickFlag(String? id) {
    var a = _art.copyWith(flag: id);
    // A parade scene follows the flag on the Prism.
    if (id != null && _sceneKey == 'flag') a = a.copyWith(scene: 'flag.$id');
    _set(a);
  }

  /// Opens the flag maker for a new flag, or to change [edit].
  Future<void> _makeFlag([_CustomFlag? edit]) async {
    final result = await PrismSheet.show<_FlagEdit>(
      context: context,
      title: edit == null
          ? tr(context, 'Make a flag', 'Crear una bandera')
          : tr(context, 'Edit flag', 'Editar bandera'),
      builder: (ctx) => _FlagMaker(
        start: edit,
        pickColor: (c) => _pickColor(c, tr(ctx, 'Stripe colour', 'Color de la franja')),
      ),
    );
    if (result == null || !mounted) return;
    final list = [..._flags];
    final at = edit == null ? -1 : list.indexWhere((f) => f.id == edit.id && f.name == edit.name);
    if (result.delete) {
      if (at >= 0) list.removeAt(at);
      setState(() => _flags = list);
      await _storeFlags();
      if (_art.flag == edit?.id) _pickFlag(null);
      return;
    }
    final made = result.flag!;
    if (at >= 0) {
      list[at] = made;
    } else {
      list.insert(0, made);
    }
    setState(() => _flags = list.take(40).toList());
    await _storeFlags();
    _pickFlag(made.id);
  }

  Widget _flagSection() {
    final es = Localizations.localeOf(context).languageCode == 'es';
    final current = _art.flag;
    final customs = [
      ..._flags,
      // A custom flag from a pasted design code that isn't saved yet.
      if (current != null &&
          current.startsWith(customFlagPrefix) &&
          !_flags.any((f) => f.id == current))
        _CustomFlag(tr(context, 'This design\'s flag', 'Bandera de este diseño'), current),
    ];
    _CustomFlag? currentCustom;
    for (final f in customs) {
      if (f.id == current) currentCustom ??= f;
    }
    Widget swatch(PrideFlag f) => SizedBox(
      width: 22,
      height: 14,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(2),
        child: CustomPaint(painter: _FlagPainter(f)),
      ),
    );
    Widget chip(String? id, String label) {
      final f = id == null ? null : prideFlagById(id);
      return Padding(
        padding: const EdgeInsets.only(right: 6),
        child: PrismChip(
          label: label,
          selected: current == id,
          avatar: f == null ? null : swatch(f),
          onTap: () => _pickFlag(id),
        ),
      );
    }

    final saved = currentCustom != null && _flags.any((f) => f.id == currentCustom!.id);
    return PrismSection(
      title: tr(context, 'Flag on the Prism', 'Bandera en el Prism'),
      description: tr(
        context,
        'Lay a pride, disability or plurality flag over the Prism, or make your own. Every stripe stays visible.',
        'Pon una bandera del orgullo, de discapacidad o plural sobre el Prism, o crea la tuya.',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                chip(null, tr(context, 'None', 'Ninguna')),
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(
                    label: tr(context, 'Make a flag', 'Crear bandera'),
                    selected: false,
                    avatar: const Icon(Icons.add, size: 16),
                    onTap: () => _makeFlag(),
                  ),
                ),
                for (final f in customs) chip(f.id, f.name.isEmpty ? tr(context, 'My flag', 'Mi bandera') : f.name),
                for (final f in prideFlags) chip(f.id, es ? f.es : f.en),
              ],
            ),
          ),
          PrismReveal(
            open: currentCustom != null,
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(
                spacing: 8,
                children: [
                  PrismButton(
                    label: saved
                        ? tr(context, 'Edit this flag', 'Editar esta bandera')
                        : tr(context, 'Save this flag', 'Guardar esta bandera'),
                    icon: saved ? Icons.edit_outlined : Icons.bookmark_add_outlined,
                    tone: PrismButtonTone.outlined,
                    onPressed: () => _makeFlag(currentCustom),
                  ),
                ],
              ),
            ),
          ),
          if (current != null || _sceneKey == 'flag')
            PrismSwitchRow(
              title: tr(context, 'Light beam in the flag\'s colours', 'Rayo de luz con los colores'),
              value: _art.trims.contains('flagBeam'),
              onChanged: (_) => _toggleTrim('flagBeam'),
              padding: EdgeInsets.zero,
            ),
        ],
      ),
    );
  }

  Future<void> _pickPhoto() async {
    final picked = await PrismImageCrop.pickBytes(context, spec: PrismCropSpec.square);
    if (picked == null || !mounted) return;
    final small = await compute(_shrinkPhoto, picked);
    if (!mounted) return;
    if (small == null) {
      PrismToast.show(context, message: tr(context, 'Couldn\'t open that picture.', 'No se pudo abrir esa imagen.'));
      return;
    }
    await loadIconPhoto(small);
    if (!mounted) return;
    _set(_art.copyWith(photo: small));
  }

  Widget _photoSection() {
    final has = _art.photo != null;
    return PrismSection(
      title: tr(context, 'Your own picture', 'Tu propia imagen'),
      description: tr(
        context,
        'Use any picture as the whole icon. Turn on the Prism to keep it on top.',
        'Usa cualquier imagen como icono completo. Activa el Prism para mantenerlo encima.',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: PrismButton(
                  label: has
                      ? tr(context, 'Change picture', 'Cambiar imagen')
                      : tr(context, 'Choose a picture', 'Elegir una imagen'),
                  icon: Icons.add_photo_alternate_outlined,
                  tone: has ? PrismButtonTone.outlined : PrismButtonTone.filled,
                  expanded: true,
                  onPressed: _pickPhoto,
                ),
              ),
              if (has) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: PrismButton(
                    label: tr(context, 'Remove picture', 'Quitar imagen'),
                    icon: Icons.hide_image_outlined,
                    tone: PrismButtonTone.outlined,
                    expanded: true,
                    onPressed: () => _set(_art.copyWith(photo: null, photoPrism: false)),
                  ),
                ),
              ],
            ],
          ),
          PrismReveal(
            open: has,
            child: PrismSwitchRow(
              title: tr(context, 'Show the Prism on top', 'Mostrar el Prism encima'),
              value: _art.photoPrism,
              onChanged: (v) => _set(_art.copyWith(photoPrism: v)),
              padding: EdgeInsets.zero,
            ),
          ),
        ],
      ),
    );
  }

  Widget _backgroundSection() {
    final theme = Theme.of(context);
    final es = Localizations.localeOf(context).languageCode == 'es';
    final pattern = _art.scene == null;
    Widget colorButton(int value, String label, IconArt Function(int) apply) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        label: label,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final c = await _pickColor(value, label);
            if (c != null) _set(apply(c));
          },
          child: Column(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Color(value),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                ),
              ),
              Text(label, style: theme.textTheme.labelSmall),
            ],
          ),
        ),
      ),
    );
    return PrismSection(
      title: tr(context, 'Background colours and detail', 'Colores y detalle del fondo'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PrismReveal(open: pattern, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Text(tr(context, 'Pattern', 'Patrón'), style: theme.textTheme.labelMedium),
            const SizedBox(height: 4),
            _strip(
              iconBackgrounds.length,
              (i) {
                final b = iconBackgrounds[i];
                final n = _bgNames[b];
                return _thumb(
                  _art.copyWith(bg: b),
                  selected: _art.bg == b,
                  size: 48,
                  label: n == null ? _trimName(b) : (es ? n.$2 : n.$1),
                  onTap: () => _set(_art.copyWith(bg: b)),
                );
              },
              height: 88,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                colorButton(_art.c1, tr(context, 'Main', 'Principal'), (c) => _art.copyWith(c1: c)),
                colorButton(_art.c2, tr(context, 'Second', 'Segundo'), (c) => _art.copyWith(c2: c)),
                colorButton(_art.c3, tr(context, 'Accent', 'Acento'), (c) => _art.copyWith(c3: c)),
              ],
            ),
            const SizedBox(height: 8),
            Text(tr(context, 'Extra layer', 'Capa extra'), style: theme.textTheme.labelMedium),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              children: [
                for (final d in iconDecos)
                  PrismChip(label: d == 'none' ? tr(context, 'None', 'Ninguna') : _trimName(d), selected: _art.deco == d, onTap: () => _set(_art.copyWith(deco: d))),
              ],
            ),
            const SizedBox(height: 8),
          ])),
          _artSlider(tr(context, 'Hue', 'Tono'), _art.hue, -180, 180, (a, v) => a.copyWith(hue: v)),
          _artSlider(tr(context, 'Saturation', 'Saturación'), _art.sat, 0, 2, (a, v) => a.copyWith(sat: v)),
          _artSlider(tr(context, 'Brightness', 'Brillo'), _art.bright, -0.6, 0.6, (a, v) => a.copyWith(bright: v)),
          Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                onPressed: () => _set(_art.copyWith(seed: _rng.nextInt(9999))),
                icon: const Icon(Icons.shuffle, size: 18),
                label: Text(tr(context, 'Shuffle details', 'Mezclar detalles')),
              ),
              TextButton(
                onPressed: () => _set(_art.copyWith(hue: 0, sat: 1, bright: 0)),
                child: Text(tr(context, 'Reset colours', 'Restablecer colores')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _frameSection() {
    final theme = Theme.of(context);
    return PrismSection(
      title: tr(context, 'Frame', 'Marco'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _swatchRow(_art.frame, (c) => _set(_art.copyWith(frame: c)), tr(context, 'Frame colour', 'Color del marco')),
          if (_art.frame != null) ...[
            const SizedBox(height: 4),
            _artSlider(tr(context, 'Thickness', 'Grosor'), _art.frameWidth, 0.005, 0.06, (a, v) => a.copyWith(frameWidth: v)),
          ],
          Text(
            tr(context, 'A ring just inside the always-visible area.', 'Un aro dentro del área siempre visible.'),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _savedSection() => PrismSection(
    title: tr(context, 'My creations', 'Mis creaciones'),
    description: _saved.isEmpty
        ? tr(context, 'Designs you save appear here.', 'Los diseños que guardes aparecen aquí.')
        : tr(context, 'Tap to open, hold to delete.', 'Toca para abrir; mantén para borrar.'),
    child: _saved.isEmpty
        ? const SizedBox.shrink()
        : _strip(
            _saved.length,
            (i) => GestureDetector(
              onLongPress: () async {
                final ok = await PrismDialog.confirm(
                  context: context,
                  title: tr(context, 'Delete "${_saved[i].name}"?', '¿Borrar "${_saved[i].name}"?'),
                  confirmLabel: tr(context, 'Delete', 'Borrar'),
                  destructive: true,
                );
                if (!ok || !mounted) return;
                setState(() => _saved = [..._saved]..removeAt(i));
                await _store();
              },
              child: _thumb(
                _saved[i].art,
                selected: false,
                label: _saved[i].name,
                onTap: () => _set(_saved[i].art),
              ),
            ),
            height: 96,
          ),
  );

  Widget _actions() {
    final theme = Theme.of(context);
    final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_isTemplate || kIsWeb)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: PrismButton(
              label: kIsWeb && !_isTemplate
                  ? tr(context, 'Use on this tab', 'Usar en esta pestaña')
                  : tr(context, 'Use as app icon', 'Usar como icono de la app'),
              icon: Icons.check,
              tone: PrismButtonTone.filled,
              expanded: true,
              onPressed: _apply,
            ),
          ),
        Row(
          children: [
            Expanded(
              child: PrismButton(
                label: tr(context, 'Save', 'Guardar'),
                icon: Icons.bookmark_add_outlined,
                tone: _isTemplate || kIsWeb ? PrismButtonTone.outlined : PrismButtonTone.filled,
                expanded: true,
                onPressed: _save,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PrismButton(
                label: tr(context, 'Export PNG', 'Exportar PNG'),
                icon: Icons.ios_share,
                tone: PrismButtonTone.outlined,
                expanded: true,
                onPressed: _export,
              ),
            ),
          ],
        ),
        if (android && !_isTemplate)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              tr(
                context,
                'Android can only use icons built into Prism as the real app icon, so your own design is saved here and exported as an image (for a launcher that supports custom icons, or anywhere else). Designs you start from a built-in icon can be used as the app icon until you change them.',
                'Android solo puede usar como icono real los iconos incluidos en Prism, así que tu diseño se guarda aquí y se exporta como imagen. Los diseños que empiezan con un icono incluido pueden usarse como icono hasta que los cambies.',
              ),
              style: theme.textTheme.bodySmall,
            ),
          ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: () => showAppIconMaker(context),
          icon: const Icon(Icons.photo_outlined, size: 18),
          label: Text(tr(context, 'Photo and emoji studio', 'Estudio de fotos y emoji')),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      key: const ValueKey('iconCreatorList'),
      controller: widget.scroll,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Text(
          tr(context, 'Icon Creator', 'Creador de iconos'),
          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        _preview(),
        const SizedBox(height: 8),
        _templatesSection(),
        _photoSection(),
        PrismReveal(
          open: _art.photo == null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [_sceneSection(), _decorSection()],
          ),
        ),
        PrismReveal(
          open: _art.photo == null || _art.photoPrism,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [_prismSection(), _flagSection()],
          ),
        ),
        PrismReveal(open: _advanced, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          _backgroundSection(),
          _frameSection(),
        ])),
        _savedSection(),
        const SizedBox(height: 8),
        _actions(),
      ],
    );
  }
}

class _FlagPainter extends CustomPainter {
  const _FlagPainter(this.flag);
  final PrideFlag flag;
  @override
  void paint(Canvas canvas, Size size) => paintPrideFlag(canvas, Offset.zero & size, flag);
  @override
  bool shouldRepaint(_FlagPainter o) => o.flag != flag;
}


// ── Flag maker ─────────────────────────────────────────────────────────

/// What the flag maker returns: a new or changed flag, or a deletion.
class _FlagEdit {
  const _FlagEdit.save(_CustomFlag this.flag) : delete = false;
  const _FlagEdit.remove() : flag = null, delete = true;
  final _CustomFlag? flag;
  final bool delete;
}

class _FlagMaker extends StatefulWidget {
  const _FlagMaker({required this.pickColor, this.start});
  final _CustomFlag? start;
  final Future<int?> Function(int? initial) pickColor;
  @override
  State<_FlagMaker> createState() => _FlagMakerState();
}

class _FlagMakerState extends State<_FlagMaker> {
  late final TextEditingController _name;
  late List<int> _stripes;
  int? _triangle;

  @override
  void initState() {
    super.initState();
    final f = widget.start == null ? null : prideFlagById(widget.start!.id);
    _name = TextEditingController(text: widget.start?.name ?? '');
    _stripes = f == null ? [0xFFFF6F91, 0xFFFFE9A8, 0xFF9AD0FF] : [...f.stripes];
    _triangle = f == null ? null : customFlagTriangle(f);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String get _id => customFlagId(_stripes, triangle: _triangle);

  Future<void> _recolor(int i) async {
    final c = await widget.pickColor(_stripes[i]);
    if (c != null && mounted) setState(() => _stripes[i] = c | 0xFF000000);
  }

  Widget _dot(int color, VoidCallback onTap, String label) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Color(color),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final flag = prideFlagById(_id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 180,
              height: 112,
              child: flag == null ? null : CustomPaint(painter: _FlagPainter(flag)),
            ),
          ),
        ),
        const SizedBox(height: 12),
        PrismTextField(controller: _name, labelText: tr(context, 'Flag name', 'Nombre de la bandera')),
        const SizedBox(height: 12),
        Text(tr(context, 'Stripes, top to bottom', 'Franjas, de arriba abajo'), style: theme.textTheme.labelMedium),
        const SizedBox(height: 4),
        for (var i = 0; i < _stripes.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                _dot(_stripes[i], () => _recolor(i), tr(context, 'Stripe ${i + 1} colour', 'Color de la franja ${i + 1}')),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(tr(context, 'Stripe ${i + 1}', 'Franja ${i + 1}'), style: theme.textTheme.bodyMedium),
                ),
                PrismIconButton(
                  icon: Icons.arrow_upward,
                  tooltip: tr(context, 'Move up', 'Subir'),
                  size: 34,
                  enabled: i > 0,
                  onPressed: () => setState(() {
                    final c = _stripes.removeAt(i);
                    _stripes.insert(i - 1, c);
                  }),
                ),
                PrismIconButton(
                  icon: Icons.arrow_downward,
                  tooltip: tr(context, 'Move down', 'Bajar'),
                  size: 34,
                  enabled: i < _stripes.length - 1,
                  onPressed: () => setState(() {
                    final c = _stripes.removeAt(i);
                    _stripes.insert(i + 1, c);
                  }),
                ),
                PrismIconButton(
                  icon: Icons.close,
                  tooltip: tr(context, 'Remove stripe', 'Quitar franja'),
                  size: 34,
                  enabled: _stripes.length > 1,
                  onPressed: () => setState(() => _stripes.removeAt(i)),
                ),
              ],
            ),
          ),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: PrismButton(
            label: tr(context, 'Add a stripe', 'Añadir franja'),
            icon: Icons.add,
            tone: PrismButtonTone.outlined,
            enabled: _stripes.length < customFlagMaxStripes,
            onPressed: () async {
              final c = await widget.pickColor(_stripes.last);
              if (c != null && mounted) setState(() => _stripes.add(c | 0xFF000000));
            },
          ),
        ),
        const SizedBox(height: 8),
        PrismSwitchRow(
          title: tr(context, 'Triangle on the left', 'Triángulo a la izquierda'),
          value: _triangle != null,
          onChanged: (v) => setState(() => _triangle = v ? 0xFF16161C : null),
          padding: EdgeInsets.zero,
        ),
        PrismReveal(
          open: _triangle != null,
          child: Row(
            children: [
              _dot(_triangle ?? 0xFF16161C, () async {
                final c = await widget.pickColor(_triangle);
                if (c != null && mounted) setState(() => _triangle = c | 0xFF000000);
              }, tr(context, 'Triangle colour', 'Color del triángulo')),
              const SizedBox(width: 10),
              Text(tr(context, 'Triangle colour', 'Color del triángulo'), style: theme.textTheme.bodyMedium),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            if (widget.start != null) ...[
              Expanded(
                child: PrismButton(
                  label: tr(context, 'Delete', 'Borrar'),
                  icon: Icons.delete_outline,
                  tone: PrismButtonTone.outlined,
                  expanded: true,
                  onPressed: () => Navigator.of(context).pop(const _FlagEdit.remove()),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: PrismButton(
                label: tr(context, 'Use this flag', 'Usar esta bandera'),
                icon: Icons.check,
                tone: PrismButtonTone.filled,
                expanded: true,
                onPressed: () => Navigator.of(context).pop(
                  _FlagEdit.save(_CustomFlag(_name.text.trim(), _id)),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
