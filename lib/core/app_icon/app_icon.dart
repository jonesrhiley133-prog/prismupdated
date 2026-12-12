import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/core/app_icon/custom_icon.dart';
import 'package:prism_plurality/core/app_icon/icon_art.dart';
import 'package:prism_plurality/core/app_icon/icon_catalog.dart';
import 'package:prism_plurality/core/app_icon/favicon.dart';

/// One choosable app icon.
@immutable
class AppIconPreset {
  const AppIconPreset(
    this.id,
    this.en,
    this.es, {
    this.plural = false,
    this.art,
    this.group = 'classic',
  });
  final String id;
  final String en;
  final String es;

  /// Plurality-themed designs (shown in their own group).
  final bool plural;

  /// Designs from the icon gallery are drawn in code (no preview file).
  final IconArt? art;

  /// Gallery group ('classic', 'plural', or one of [iconArtGroups]).
  final String group;

  /// Preview image bundled with the app.
  String get asset => 'assets/app_icons/$id.png';
}

/// The icons people can pick (Settings › Appearance › App icon). Android
/// has a matching launcher alias for each id (see AndroidManifest.xml).
const appIconPresets = [
  AppIconPreset('classic', 'Classic', 'Clásico'),
  AppIconPreset('nebula', 'Nebula', 'Nebulosa'),
  AppIconPreset('aurora', 'Aurora', 'Aurora'),
  AppIconPreset('halo', 'Halo', 'Halo'),
  AppIconPreset('lunar', 'Lunar', 'Lunar'),
  AppIconPreset('ember', 'Ember', 'Brasa'),
  AppIconPreset('abyss', 'Abyss', 'Abismo'),
  AppIconPreset('bloom', 'Bloom', 'Flor'),
  AppIconPreset('void', 'Void', 'Vacío'),
  AppIconPreset('spectrum', 'Spectrum', 'Espectro'),
  AppIconPreset('frost', 'Frost', 'Escarcha'),
  AppIconPreset('twilight', 'Twilight', 'Crepúsculo'),
  AppIconPreset('verdant', 'Verdant', 'Verdor'),
  AppIconPreset('starlight', 'Starlight', 'Luz estelar'),
  AppIconPreset('solstice', 'Solstice', 'Solsticio'),
  AppIconPreset('eclipse', 'Eclipse', 'Eclipse'),
  AppIconPreset('opal', 'Opal', 'Ópalo'),
  AppIconPreset('obsidian', 'Obsidian', 'Obsidiana'),
  AppIconPreset('ultraviolet', 'Ultraviolet', 'Ultravioleta'),
  AppIconPreset('tide', 'Tide', 'Marea'),
  AppIconPreset('constellation', 'Constellation', 'Constelación', plural: true),
  AppIconPreset('facets', 'Facets', 'Facetas', plural: true),
  AppIconPreset('moons', 'Many Moons', 'Muchas lunas', plural: true),
  AppIconPreset('chrysalis', 'Chrysalis', 'Crisálida', plural: true),
  AppIconPreset('headspace', 'Headspace', 'Espacio interior', plural: true),
  AppIconPreset('harmony', 'Harmony', 'Armonía', plural: true),
  AppIconPreset('garden', 'Garden', 'Jardín', plural: true),
  AppIconPreset('reflection', 'Reflection', 'Reflejo', plural: true),
  AppIconPreset('murmuration', 'Murmuration', 'Bandada', plural: true),
  AppIconPreset('threads', 'Threads', 'Hilos', plural: true),
  AppIconPreset('lanterns', 'Lanterns', 'Faroles', plural: true),
  AppIconPreset('chorus', 'Chorus', 'Coro', plural: true),
];

List<AppIconPreset>? _all;

/// Every icon in the main gallery: the original 32, the 60 gallery designs
/// and the 20 plurality designs. Seasonal icons are launcher icons too (see
/// [appIconPresetById]) but are listed by holiday instead.
List<AppIconPreset> get allAppIconPresets => _all ??= [
  for (final p in appIconPresets)
    AppIconPreset(
      p.id,
      p.en,
      p.es,
      plural: p.plural,
      group: p.plural ? 'plural' : 'classic',
    ),
  for (final d in permanentIconDesigns)
    AppIconPreset(d.id, d.en, d.es, art: d.art, group: d.group),
  for (final d in pluralIconDesigns)
    AppIconPreset(d.id, d.en, d.es, art: d.art, group: 'plural', plural: true),
  for (final d in prideFlagIconDesigns)
    AppIconPreset(d.id, d.en, d.es, art: d.art, group: 'flags'),
];

/// Any launcher icon by id, seasonal ones included.
AppIconPreset? appIconPresetById(String id) {
  for (final p in allAppIconPresets) {
    if (p.id == id) return p;
  }
  final d = iconDesignById(id);
  if (d == null) return null;
  return AppIconPreset(d.id, d.en, d.es, art: d.art, group: d.group);
}

/// PNG bytes of a gallery design at [size] px.
Future<Uint8List> renderIconArtPng(IconArt art, int size) async {
  final logo = await prismLogoImage();
  final img = await renderIconArtImage(art, size, logo: logo);
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  return bytes!.buffer.asUint8List();
}

/// Where changing the icon works: the Android launcher and the browser tab.
bool get appIconSupported =>
    kIsWeb || defaultTargetPlatform == TargetPlatform.android;

class AppIconService {
  const AppIconService();
  static const _channel = MethodChannel('com.prismplural.prism/app_icon');
  static const _key = 'prism.appIcon';

  /// The icon the person picked themselves (automatic seasonal icons go
  /// back to this one when the holiday ends).
  static const _chosenKey = 'prism.appIcon.chosen';

  static const _customKey = 'prism.appIcon.custom';
  static const _specKey = 'prism.appIcon.customSpec';

  Future<String> current() async {
    try {
      if ((await SharedPreferences.getInstance()).getString(_key) == 'custom') {
        return 'custom';
      }
    } catch (_) {}
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        return await _channel.invokeMethod<String>('current') ?? 'classic';
      } catch (_) {
        return 'classic';
      }
    }
    try {
      return (await SharedPreferences.getInstance()).getString(_key) ??
          'classic';
    } catch (_) {
      return 'classic';
    }
  }

  /// The icon the person last picked themselves.
  Future<String> chosen() async {
    try {
      final p = await SharedPreferences.getInstance();
      return p.getString(_chosenKey) ?? p.getString(_key) ?? 'classic';
    } catch (_) {
      return 'classic';
    }
  }

  /// Switches the real launcher icon (Android) or tab icon (web). Returns
  /// false where it isn't supported. [remember] is false for automatic
  /// seasonal switches, so the person's own choice can be restored.
  Future<bool> set(String id, {bool remember = true}) async {
    final preset = appIconPresetById(id);
    if (preset == null) return false;
    if (kIsWeb) {
      final art = preset.art;
      if (art == null) {
        setFavicon('icons/app/$id.png');
      } else {
        setFavicon(
          'data:image/png;base64,${base64Encode(await renderIconArtPng(art, 128))}',
        );
      }
    } else if (defaultTargetPlatform == TargetPlatform.android) {
      final ok = await _channel.invokeMethod<bool>('set', {'id': id}) ?? false;
      if (!ok) return false;
    } else {
      return false;
    }
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_key, id);
      if (remember) await p.setString(_chosenKey, id);
    } catch (_) {}
    return true;
  }
}

extension SeasonalAppIcon on AppIconService {
  static const autoKey = 'prism.appIcon.seasonAuto';

  /// Makes a seasonal design the real app icon (each one is built into the
  /// app, so this is the launcher icon itself, not a shortcut).
  Future<bool> setDesign(IconDesign d, {bool remember = true}) async {
    try {
      return await set(d.id, remember: remember);
    } catch (_) {
      return false;
    }
  }

  Future<bool> autoSeasonal() async {
    try {
      return (await SharedPreferences.getInstance()).getBool(autoKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> setAutoSeasonal(bool on) async {
    try {
      await (await SharedPreferences.getInstance()).setBool(autoKey, on);
    } catch (_) {}
  }
}

extension CustomAppIcon on AppIconService {
  /// The saved custom icon (small PNG), if any.
  Future<Uint8List?> customPng() async {
    try {
      final v = (await SharedPreferences.getInstance()).getString(
        AppIconService._customKey,
      );
      return v == null ? null : base64Decode(v);
    } catch (_) {
      return null;
    }
  }

  Future<CustomIconSpec?> customSpec() async {
    try {
      final v = (await SharedPreferences.getInstance()).getString(
        AppIconService._specKey,
      );
      return v == null
          ? null
          : CustomIconSpec.fromJson(
              (jsonDecode(v) as Map).cast<String, Object?>(),
            );
    } catch (_) {
      return null;
    }
  }

  /// Saves a custom icon. Web: it becomes the browser tab icon. Android can
  /// only use icons built into the app as the launcher icon, so there it is
  /// saved for export and the launcher icon is left alone (no shortcut is
  /// added). Returns whether it became the icon.
  Future<bool> setCustom(CustomIconSpec spec) async {
    final small = await renderCustomIcon(spec, size: 256);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(AppIconService._customKey, base64Encode(small));
      await prefs.setString(AppIconService._specKey, jsonEncode(spec.toJson()));
    } catch (_) {}
    if (!kIsWeb) return false;
    setFavicon('data:image/png;base64,${base64Encode(small)}');
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(AppIconService._key, 'custom');
      await prefs.setString(AppIconService._chosenKey, 'custom');
    } catch (_) {}
    return true;
  }
}

/// The saved custom icon image (for previews and the web sidebar).
final customAppIconProvider = FutureProvider<Uint8List?>((ref) {
  ref.watch(appIconProvider);
  return ref.read(appIconServiceProvider).customPng();
});

final appIconServiceProvider = Provider<AppIconService>(
  (ref) => const AppIconService(),
);

class AppIconNotifier extends AsyncNotifier<String> {
  @override
  Future<String> build() => ref.read(appIconServiceProvider).current();

  Future<bool> select(String id, {bool remember = true}) async {
    final ok = await ref.read(appIconServiceProvider).set(id, remember: remember);
    if (ok) state = AsyncData(id);
    return ok;
  }

  Future<bool> selectCustom(CustomIconSpec spec) async {
    final ok = await ref.read(appIconServiceProvider).setCustom(spec);
    if (ok) state = const AsyncData('custom');
    return ok;
  }
}

final appIconProvider = AsyncNotifierProvider<AppIconNotifier, String>(
  AppIconNotifier.new,
);
