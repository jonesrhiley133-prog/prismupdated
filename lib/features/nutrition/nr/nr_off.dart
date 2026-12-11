// Open Food Facts lookups (barcode and text search). Only used when the
// person turned on online lookup in Nourish settings; manual entry always
// works without it. Requests carry Prism's generic app identifier and the
// search words or barcode only — nothing about the person.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:prism_plurality/core/services/build_info.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_data.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

class NrOffProduct {
  const NrOffProduct({
    required this.code,
    required this.name,
    this.brand,
    this.serving,
    this.ingredients = const [],
    this.allergens = const [],
    this.nutrition = const {},
    this.basis = 'serving',
  });
  final String code;
  final String name;
  final String? brand;
  final String? serving;
  final List<String> ingredients;
  final List<String> allergens;

  /// Only the nutrients the product lists; missing ones are left out.
  final Map<String, num> nutrition;

  /// "serving" or "100g": what [nutrition] refers to.
  final String basis;

  String get displayName => brand == null || brand!.isEmpty || name.toLowerCase().contains(brand!.toLowerCase())
      ? name
      : '$name ($brand)';
}

/// Maps Open Food Facts allergen tags to Nourish keys.
const _allergenMap = {
  'en:gluten': 'gluten',
  'en:milk': 'dairy',
  'en:eggs': 'egg',
  'en:peanuts': 'peanut',
  'en:nuts': 'treenut',
  'en:soybeans': 'soy',
  'en:fish': 'fish',
  'en:crustaceans': 'shellfish',
  'en:molluscs': 'shellfish',
  'en:sesame-seeds': 'sesame',
  'en:mustard': 'mustard',
  'en:celery': 'celery',
};

/// Nutriment keys: (OFF key, Nourish key, multiplier to Nourish unit).
const _nutriments = [
  ('energy-kcal', 'kcal', 1.0),
  ('proteins', 'protein', 1.0),
  ('carbohydrates', 'carbs', 1.0),
  ('fat', 'fat', 1.0),
  ('fiber', 'fiber', 1.0),
  ('sugars', 'sugar', 1.0),
  ('sodium', 'sodium', 1000.0),
  ('calcium', 'calcium', 1000.0),
  ('iron', 'iron', 1000.0),
  ('potassium', 'potassium', 1000.0),
  ('vitamin-c', 'vitc', 1000.0),
  ('vitamin-d', 'vitd', 1000000.0),
  ('caffeine', 'caffeine', 1000.0),
];

@visibleForTesting
NrOffProduct? nrOffParse(Map<String, dynamic> p, String code) {
  final name = (p['product_name'] as String?)?.trim();
  if (name == null || name.isEmpty) return null;
  final n = p['nutriments'] is Map ? Map<String, dynamic>.from(p['nutriments'] as Map) : const <String, dynamic>{};
  final hasServing = n.keys.any((k) => k.endsWith('_serving'));
  final suffix = hasServing ? '_serving' : '_100g';
  final out = <String, num>{};
  for (final (k, key, mult) in _nutriments) {
    final v = n['$k$suffix'];
    if (v is num) {
      final x = v * mult;
      out[key] = x >= 10 ? x.round() : double.parse(x.toStringAsFixed(1));
    }
  }
  final brands = (p['brands'] as String?)?.split(',').first.trim();
  final ing = (p['ingredients_text'] as String?)?.trim();
  return NrOffProduct(
    code: code,
    name: name,
    brand: brands == null || brands.isEmpty ? null : brands,
    serving: (p['serving_size'] as String?)?.trim().isEmpty ?? true ? null : (p['serving_size'] as String).trim(),
    ingredients: ing == null || ing.isEmpty
        ? const []
        : [for (final x in ing.split(RegExp(r',(?![^(]*\))'))) if (x.trim().isNotEmpty) x.trim()].take(30).toList(),
    allergens: {
      for (final t in (p['allergens_tags'] as List? ?? const []))
        if (_allergenMap[t] != null) _allergenMap[t]!,
    }.toList(),
    nutrition: out,
    basis: hasServing ? 'serving' : '100g',
  );
}

abstract final class NrOff {
  static const _host = 'world.openfoodfacts.org';
  static const _fields =
      'code,product_name,brands,serving_size,nutriments,allergens_tags,ingredients_text';
  static final _cache = <String, Object?>{};

  static Map<String, String> get _headers => {'User-Agent': BuildInfo.userAgent, 'Accept': 'application/json'};

  /// Looks a barcode up; null when not found or offline.
  static Future<NrOffProduct?> lookup(String code) async {
    final clean = code.replaceAll(RegExp(r'\D'), '');
    if (clean.isEmpty) return null;
    if (_cache.containsKey(clean)) return _cache[clean] as NrOffProduct?;
    try {
      final r = await http
          .get(Uri.https(_host, '/api/v2/product/$clean.json', {'fields': _fields}), headers: _headers)
          .timeout(const Duration(seconds: 12));
      if (r.statusCode != 200) return null;
      final j = jsonDecode(r.body);
      if (j is! Map || j['status'] != 1 || j['product'] is! Map) {
        _cache[clean] = null;
        return null;
      }
      final p = nrOffParse(Map<String, dynamic>.from(j['product'] as Map), clean);
      _cache[clean] = p;
      return p;
    } catch (_) {
      return null;
    }
  }

  /// Text search; empty on failure.
  static Future<List<NrOffProduct>> search(String q) async {
    final t = q.trim();
    if (t.length < 3) return const [];
    final key = 'q:${t.toLowerCase()}';
    if (_cache[key] is List<NrOffProduct>) return _cache[key] as List<NrOffProduct>;
    try {
      final r = await http
          .get(
            Uri.https(_host, '/cgi/search.pl', {
              'search_terms': t,
              'search_simple': '1',
              'action': 'process',
              'json': '1',
              'page_size': '20',
              'fields': _fields,
            }),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 15));
      if (r.statusCode != 200) return const [];
      final j = jsonDecode(r.body);
      if (j is! Map || j['products'] is! List) return const [];
      final out = [
        for (final p in j['products'] as List)
          if (p is Map) ?nrOffParse(Map<String, dynamic>.from(p), '${p['code'] ?? ''}'),
      ];
      _cache[key] = out;
      return out;
    } catch (_) {
      return const [];
    }
  }
}

/// Opens the camera to read a barcode. Falls back to typing it in.
Future<String?> nrScanBarcode(BuildContext context) => PrismSheet.show<String>(
  context: context,
  title: nrL(context, 'Scan a barcode', 'Escanear código'),
  builder: (ctx) => const _Scanner(),
);

class _Scanner extends StatefulWidget {
  const _Scanner();
  @override
  State<_Scanner> createState() => _ScannerState();
}

class _ScannerState extends State<_Scanner> {
  final _ctl = MobileScannerController(
    formats: const [BarcodeFormat.ean13, BarcodeFormat.ean8, BarcodeFormat.upcA, BarcodeFormat.upcE],
  );
  final _typed = TextEditingController();
  bool _done = false;
  bool _camera = !kIsWeb;

  @override
  void dispose() {
    _ctl.dispose();
    _typed.dispose();
    super.dispose();
  }

  void _finish(String code) {
    if (_done) return;
    _done = true;
    Navigator.of(context).pop(code);
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (_camera)
        ClipRRect(
          borderRadius: BorderRadius.circular(PrismShapes.of(context).radius(16)),
          child: SizedBox(
            height: 260,
            child: MobileScanner(
              controller: _ctl,
              errorBuilder: (ctx, err) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) setState(() => _camera = false);
                });
                return const SizedBox.shrink();
              },
              onDetect: (c) {
                final v = c.barcodes.firstOrNull?.rawValue;
                if (v != null && v.isNotEmpty) _finish(v);
              },
            ),
          ),
        ),
      const SizedBox(height: 12),
      PrismTextField(
        controller: _typed,
        labelText: nrL(context, 'Or type the number', 'O escribe el número'),
        keyboardType: TextInputType.number,
        onSubmitted: (v) => v.trim().isEmpty ? null : _finish(v.trim()),
      ),
      const SizedBox(height: 8),
      Align(
        alignment: Alignment.centerRight,
        child: PrismButton(
          label: nrL(context, 'Use number', 'Usar número'),
          tone: PrismButtonTone.filled,
          onPressed: () => _typed.text.trim().isEmpty ? null : _finish(_typed.text.trim()),
        ),
      ),
    ],
  );
}
