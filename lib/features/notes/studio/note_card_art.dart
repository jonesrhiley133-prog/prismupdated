/// Note card appearances: a library of painted backgrounds (no image
/// assets, so they cost almost no memory) plus each note's own look.
///
/// A look is stored in the note's meta record under [CardLook.key]; notes
/// without one use the plain theme surface, so nothing changes for
/// existing notes until someone picks an appearance.
library;

import 'package:prism_plurality/shared/theme/look_theme.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

// ─────────────────────────────── Categories ───────────────────────────────

abstract final class NoteArtCategory {
  static const celestial = 'celestial';
  static const cozy = 'cozy';
  static const nature = 'nature';
  static const stationery = 'stationery';
  static const cutecore = 'cutecore';
  static const gothic = 'gothic';
  static const grunge = 'grunge';
  static const futuristic = 'futuristic';
  static const cyberpunk = 'cyberpunk';
  static const cottagecore = 'cottagecore';
  static const academic = 'academic';
  static const retro = 'retro';
  static const minimalist = 'minimalist';
  static const seasonal = 'seasonal';
  static const abstract = 'abstract';
  static const pixel = 'pixel';
  static const values = [celestial, cozy, nature, stationery, cutecore, gothic, grunge, futuristic, cyberpunk, cottagecore, academic, retro, minimalist, seasonal, abstract, pixel];

  static String label(String c, {bool es = false}) => switch (c) {
    celestial => es ? 'Celeste' : 'Celestial',
    cozy => es ? 'Acogedor' : 'Cozy',
    nature => es ? 'Naturaleza' : 'Nature',
    stationery => es ? 'Papelería' : 'Stationery',
    cutecore => 'Cutecore',
    gothic => es ? 'Gótico' : 'Gothic',
    grunge => 'Grunge',
    futuristic => es ? 'Futurista' : 'Futuristic',
    cyberpunk => 'Cyberpunk',
    cottagecore => 'Cottagecore',
    academic => es ? 'Académico' : 'Academic',
    retro => 'Retro',
    minimalist => es ? 'Minimalista' : 'Minimalist',
    seasonal => es ? 'De temporada' : 'Seasonal',
    abstract => es ? 'Abstracto' : 'Abstract',
    pixel => 'Pixel art',
    _ => c,
  };
}

// ─────────────────────────────── Presets ───────────────────────────────

/// One painted background.
class NoteArtPreset {
  const NoteArtPreset(this.id, this.category, this.en, this.es, this.top, this.bottom, this.ink, this.motifs);
  final String id;
  final String category;
  final String en;
  final String es;

  /// Background gradient, top to bottom.
  final int top, bottom;

  /// Colour the illustration is drawn in.
  final int ink;
  final List<String> motifs;

  String name({bool es = false}) => es ? this.es : en;
  bool get isDark => Color.lerp(Color(top), Color(bottom), 0.5)!.computeLuminance() < 0.4;
}

NoteArtPreset _p(String id, String cat, String en, String es, int top, int bottom, int ink, List<String> motifs) => NoteArtPreset(id, cat, en, es, top, bottom, ink, motifs);

const _c = NoteArtCategory.celestial,
    _z = NoteArtCategory.cozy,
    _n = NoteArtCategory.nature,
    _s = NoteArtCategory.stationery,
    _cu = NoteArtCategory.cutecore,
    _g = NoteArtCategory.gothic,
    _gr = NoteArtCategory.grunge,
    _f = NoteArtCategory.futuristic,
    _cy = NoteArtCategory.cyberpunk,
    _co = NoteArtCategory.cottagecore,
    _a = NoteArtCategory.academic,
    _r = NoteArtCategory.retro,
    _m = NoteArtCategory.minimalist,
    _se = NoteArtCategory.seasonal,
    _ab = NoteArtCategory.abstract,
    _px = NoteArtCategory.pixel;

/// Every built-in background.
final List<NoteArtPreset> noteArtPresets = [
  // Celestial
  _p('moonlight', _c, 'Moonlight', 'Luz de luna', 0xFF2B2152, 0xFF473878, 0xFFF1E8FF, ['moon', 'stars', 'clouds']),
  _p('moonlight-dawn', _c, 'Moonlight dawn', 'Luna al alba', 0xFFFCE7F3, 0xFFE9D5FF, 0xFF7C5CBF, ['moon', 'stars', 'clouds']),
  _p('constellations', _c, 'Constellations', 'Constelaciones', 0xFF101934, 0xFF1F2E5C, 0xFFD6E4FF, ['constellation', 'stars']),
  _p('constellations-paper', _c, 'Star chart', 'Carta estelar', 0xFFF4F1E8, 0xFFE8E2D0, 0xFF3B4A78, ['constellation', 'stars']),
  _p('nebula', _c, 'Nebula', 'Nebulosa', 0xFF1A0F2E, 0xFF35184F, 0xFFE879F9, ['nebula', 'stars']),
  _p('nebula-teal', _c, 'Teal nebula', 'Nebulosa turquesa', 0xFF071E26, 0xFF0F3B46, 0xFF5EEAD4, ['nebula', 'stars']),
  _p('night-clouds', _c, 'Night clouds', 'Nubes nocturnas', 0xFF1E2747, 0xFF33406B, 0xFFE0E7FF, ['clouds', 'stars']),
  _p('pastel-clouds', _c, 'Pastel clouds', 'Nubes pastel', 0xFFE0F2FE, 0xFFF5E1FF, 0xFFFFFFFF, ['clouds', 'sparkles']),
  _p('shooting-stars', _c, 'Shooting stars', 'Estrellas fugaces', 0xFF1C1836, 0xFF2E2559, 0xFFFFF1C2, ['shooting', 'stars']),
  _p('wish', _c, 'Make a wish', 'Pide un deseo', 0xFFFFF7ED, 0xFFFDE68A, 0xFFB45309, ['shooting', 'sparkles']),
  _p('planets', _c, 'Planets', 'Planetas', 0xFF141026, 0xFF251C45, 0xFFFDBA74, ['planet', 'stars']),
  _p('ringed-planet', _c, 'Ringed planet', 'Planeta con anillos', 0xFFEDE9FE, 0xFFDDD6FE, 0xFF6D28D9, ['planet', 'sparkles']),
  _p('aurora', _c, 'Aurora', 'Aurora', 0xFF0B1A2A, 0xFF10273D, 0xFF6EE7B7, ['aurora', 'stars']),
  _p('aurora-rose', _c, 'Rose aurora', 'Aurora rosa', 0xFF1F1030, 0xFF2E1840, 0xFFF9A8D4, ['aurora', 'stars']),
  _p('deep-space', _c, 'Deep space', 'Espacio profundo', 0xFF05060F, 0xFF0E1126, 0xFFFFFFFF, ['deepstars', 'planet']),
  _p('starfield', _c, 'Starfield', 'Campo de estrellas', 0xFF0F172A, 0xFF1E293B, 0xFFE2E8F0, ['deepstars', 'shooting']),
  // Cozy
  _p('reading-corner', _z, 'Reading corner', 'Rincón de lectura', 0xFFFFF4E6, 0xFFF6E0C3, 0xFF8B5E3C, ['books', 'lamp']),
  _p('reading-night', _z, 'Reading at night', 'Leer de noche', 0xFF2A1E18, 0xFF3D2B20, 0xFFF5C27A, ['books', 'lamp']),
  _p('rainy-window', _z, 'Rainy window', 'Ventana lluviosa', 0xFFDCE3EC, 0xFFC4CFDC, 0xFF4B5D78, ['window', 'drops']),
  _p('storm-window', _z, 'Stormy evening', 'Tarde de tormenta', 0xFF1F2733, 0xFF2D3846, 0xFF9FB4CE, ['window', 'drops']),
  _p('bedroom', _z, 'Bedroom', 'Dormitorio', 0xFFFDF2F8, 0xFFF5D0E6, 0xFF9D4E7A, ['bed', 'stars']),
  _p('sleepy-room', _z, 'Sleepy room', 'Cuarto soñoliento', 0xFF231C3A, 0xFF332850, 0xFFD8C9FF, ['bed', 'moon']),
  _p('coffee-shop', _z, 'Coffee shop', 'Cafetería', 0xFFF7EBDD, 0xFFEAD3B8, 0xFF6F4A2F, ['mug', 'stroke']),
  _p('late-latte', _z, 'Late latte', 'Café tardío', 0xFF2B1F1A, 0xFF3B2A22, 0xFFE8C9A6, ['mug', 'sparkles']),
  _p('warm-lamp', _z, 'Warm lighting', 'Luz cálida', 0xFFFFF7E0, 0xFFFDE5B5, 0xFFB7791F, ['lamp', 'sparkles']),
  _p('candle', _z, 'Candlelight', 'Luz de vela', 0xFF2A1A0F, 0xFF3A2414, 0xFFFFC56B, ['lamp', 'stars']),
  _p('blanket', _z, 'Blankets', 'Mantas', 0xFFFBEFEF, 0xFFF3DCDC, 0xFFB45C5C, ['blanket', 'hearts']),
  _p('plaid', _z, 'Plaid throw', 'Manta de cuadros', 0xFFF0F4EC, 0xFFDCE6D2, 0xFF55704A, ['blanket', 'stroke']),
  _p('stuffed-bear', _z, 'Stuffed bear', 'Osito de peluche', 0xFFFFF3E8, 0xFFF9DFC8, 0xFF9A6A43, ['bear', 'hearts']),
  _p('plush-bunny', _z, 'Plush friends', 'Peluches', 0xFFF3EEFF, 0xFFE3D9FF, 0xFF7A63B8, ['bear', 'sparkles']),
  _p('bookshelf', _z, 'Bookshelves', 'Estanterías', 0xFFF5EFE6, 0xFFE7DCCB, 0xFF7B5536, ['books', 'plant']),
  _p('library-night', _z, 'Library night', 'Biblioteca de noche', 0xFF1E1A16, 0xFF2C2620, 0xFFD9B77E, ['books', 'moon']),
  // Nature
  _p('wildflowers', _n, 'Wildflowers', 'Flores silvestres', 0xFFF4FBEF, 0xFFE2F2D6, 0xFFDB6F9E, ['flowers']),
  _p('meadow-dusk', _n, 'Meadow at dusk', 'Prado al atardecer', 0xFF2B2440, 0xFF3D3156, 0xFFF0ABFC, ['flowers', 'stars']),
  _p('forest', _n, 'Forest', 'Bosque', 0xFFEAF4EC, 0xFFD3E8D7, 0xFF2F6B45, ['trees']),
  _p('night-forest', _n, 'Night forest', 'Bosque nocturno', 0xFF0F1E18, 0xFF183026, 0xFF7BC59A, ['trees', 'moon']),
  _p('botanical', _n, 'Botanical', 'Botánico', 0xFFF6F8F1, 0xFFE6EDDB, 0xFF4E7A45, ['leaves']),
  _p('monstera', _n, 'Monstera', 'Monstera', 0xFF15281F, 0xFF1E3A2C, 0xFF6FCF97, ['leaves', 'plant']),
  _p('mountains', _n, 'Mountains', 'Montañas', 0xFFEAF1F8, 0xFFD5E2EF, 0xFF5A7595, ['mountains', 'sun']),
  _p('alpine-night', _n, 'Alpine night', 'Noche alpina', 0xFF141C2E, 0xFF1F2A44, 0xFFAFC3E8, ['mountains', 'moon']),
  _p('ocean', _n, 'Ocean', 'Océano', 0xFFE6F6FA, 0xFFC9EAF2, 0xFF2B7A99, ['waves', 'sun']),
  _p('deep-sea', _n, 'Deep sea', 'Mar profundo', 0xFF06223A, 0xFF0A3354, 0xFF7DD3FC, ['waves', 'sparkles']),
  _p('garden', _n, 'Garden', 'Jardín', 0xFFFDF8EE, 0xFFF3EBD5, 0xFF6C8E3E, ['flowers', 'leaves']),
  _p('greenhouse', _n, 'Greenhouse', 'Invernadero', 0xFFEFF7F1, 0xFFDAEEDF, 0xFF3D7A57, ['plant', 'leaves']),
  _p('autumn', _n, 'Autumn leaves', 'Hojas de otoño', 0xFFFFF4E5, 0xFFFBE2C2, 0xFFC2551F, ['fallleaves']),
  _p('autumn-dusk', _n, 'Autumn dusk', 'Otoño al anochecer', 0xFF2D1B12, 0xFF3F261A, 0xFFF59E5B, ['fallleaves', 'moon']),
  _p('watercolor', _n, 'Watercolour hills', 'Colinas en acuarela', 0xFFFBF7F2, 0xFFF0E9DF, 0xFF7FA3C9, ['blobs', 'mountains']),
  _p('watercolor-rose', _n, 'Watercolour rose', 'Acuarela rosa', 0xFFFFF5F7, 0xFFFBE4EA, 0xFFE58FA8, ['blobs', 'flowers']),
  // Stationery
  _p('grid-paper', _s, 'Grid paper', 'Papel cuadriculado', 0xFFFDFDFB, 0xFFF7F7F2, 0xFF8FB3D9, ['grid']),
  _p('blueprint', _s, 'Blueprint', 'Plano', 0xFF173A66, 0xFF1D4679, 0xFFBFDBFE, ['grid', 'stroke']),
  _p('notebook-paper', _s, 'Notebook paper', 'Papel de cuaderno', 0xFFFFFFFF, 0xFFFAFAF5, 0xFF93B5DD, ['lines']),
  _p('legal-pad', _s, 'Legal pad', 'Bloc amarillo', 0xFFFFF9C4, 0xFFFFF59D, 0xFF8DA9C4, ['lines']),
  _p('sticky-yellow', _s, 'Sticky note', 'Nota adhesiva', 0xFFFFF3A3, 0xFFFFEB7A, 0xFFB59F2C, ['fold']),
  _p('sticky-pink', _s, 'Pink sticky note', 'Nota adhesiva rosa', 0xFFFFD6E7, 0xFFFFC1DA, 0xFFC2588A, ['fold']),
  _p('dotted', _s, 'Dotted paper', 'Papel punteado', 0xFFFCFBF8, 0xFFF4F2EC, 0xFF9CA3AF, ['dots']),
  _p('dotted-night', _s, 'Dotted dark', 'Punteado oscuro', 0xFF1C1C22, 0xFF24242C, 0xFF6B7280, ['dots']),
  _p('vintage', _s, 'Vintage paper', 'Papel antiguo', 0xFFF3E7CF, 0xFFE6D3AE, 0xFF8A6B3F, ['vintage']),
  _p('parchment', _s, 'Parchment', 'Pergamino', 0xFFEADBB8, 0xFFD9C495, 0xFF6E5330, ['vintage', 'stroke']),
  _p('washi', _s, 'Washi tape', 'Cinta washi', 0xFFFFFBF5, 0xFFF8F0E3, 0xFFE59AB0, ['washi', 'dots']),
  _p('washi-mint', _s, 'Mint washi', 'Washi menta', 0xFFF4FBF8, 0xFFE4F4EC, 0xFF5BB592, ['washi', 'grid']),
  _p('scrapbook', _s, 'Scrapbook', 'Álbum de recortes', 0xFFF7EDE2, 0xFFEFDCC9, 0xFFB86B4B, ['torn', 'washi']),
  _p('kraft', _s, 'Kraft paper', 'Papel kraft', 0xFFD9B98C, 0xFFC9A574, 0xFF6B4B2A, ['torn', 'stroke']),
  _p('minimal-sketch', _s, 'Minimal sketch', 'Boceto mínimo', 0xFFFFFFFF, 0xFFF6F6F6, 0xFF9CA3AF, ['pencil', 'stroke']),
  _p('ink-sketch', _s, 'Ink sketch', 'Boceto en tinta', 0xFF1A1A1A, 0xFF222222, 0xFFD4D4D4, ['pencil', 'stroke']),
  // Cutecore
  _p('cute-hearts', _cu, 'Little hearts', 'Corazoncitos', 0xFFFFE4F0, 0xFFFFD1E6, 0xFFF472B6, ['hearts', 'sparkles']),
  _p('cute-cat', _cu, 'Kitty', 'Gatito', 0xFFFFF1F6, 0xFFFDE2EE, 0xFFDB6A9C, ['cat', 'hearts']),
  _p('cute-sky', _cu, 'Candy sky', 'Cielo de caramelo', 0xFFE0F2FF, 0xFFFCE7F3, 0xFFFFFFFF, ['clouds', 'hearts']),
  _p('cute-bear', _cu, 'Honey bear', 'Osito de miel', 0xFFFFF8E1, 0xFFFFECB3, 0xFFC08A3E, ['bear', 'sparkles']),
  // Gothic
  _p('gothic-moon', _g, 'Gothic moon', 'Luna gótica', 0xFF120D14, 0xFF1E1522, 0xFFC4B5FD, ['moon', 'bats']),
  _p('cobweb', _g, 'Cobwebs', 'Telarañas', 0xFF151515, 0xFF202020, 0xFFBDBDBD, ['cobweb', 'bats']),
  _p('velvet', _g, 'Velvet rose', 'Rosa de terciopelo', 0xFF2A0A14, 0xFF3D0F1E, 0xFFF0A3B8, ['flowers', 'cobweb']),
  _p('crypt', _g, 'Candle crypt', 'Cripta', 0xFF17131A, 0xFF231D27, 0xFFE5B567, ['lamp', 'bats']),
  // Grunge
  _p('grunge-splatter', _gr, 'Splatter', 'Salpicaduras', 0xFF2A2A2A, 0xFF333333, 0xFFE5E5E5, ['splatter', 'scratches']),
  _p('grunge-zine', _gr, 'Zine', 'Fanzine', 0xFFEDEAE2, 0xFFDCD7CA, 0xFF2B2B2B, ['torn', 'scratches']),
  _p('grunge-denim', _gr, 'Faded denim', 'Mezclilla gastada', 0xFF2F3F57, 0xFF3A4C66, 0xFFB8C7DB, ['scratches', 'stroke']),
  _p('grunge-rust', _gr, 'Rust', 'Óxido', 0xFF3A2219, 0xFF4A2C20, 0xFFE6A07A, ['splatter', 'torn']),
  // Futuristic
  _p('future-circuit', _f, 'Circuit', 'Circuito', 0xFF0B1220, 0xFF111C30, 0xFF38BDF8, ['circuit']),
  _p('future-chrome', _f, 'Chrome', 'Cromo', 0xFFF1F5F9, 0xFFDCE3EB, 0xFF64748B, ['circuit', 'shapes']),
  _p('future-orbit', _f, 'Orbit', 'Órbita', 0xFF0F0F1F, 0xFF1A1A33, 0xFFA5B4FC, ['planet', 'circuit']),
  _p('future-hologram', _f, 'Hologram', 'Holograma', 0xFFE0FBFF, 0xFFF3E8FF, 0xFF7C3AED, ['shapes', 'sparkles']),
  // Cyberpunk
  _p('cyber-grid', _cy, 'Neon grid', 'Rejilla neón', 0xFF140A26, 0xFF240F3D, 0xFFFF4FD8, ['neongrid', 'sun']),
  _p('cyber-city', _cy, 'Neon city', 'Ciudad neón', 0xFF0A0F1F, 0xFF151B33, 0xFF22D3EE, ['neongrid', 'drops']),
  _p('cyber-acid', _cy, 'Acid', 'Ácido', 0xFF0A1A0A, 0xFF0F260F, 0xFFA3E635, ['circuit', 'scratches']),
  _p('cyber-sunset', _cy, 'Synth sunset', 'Atardecer synth', 0xFF2A0F3A, 0xFF4A1450, 0xFFFDBA74, ['sunset', 'neongrid']),
  // Cottagecore
  _p('cottage-mushrooms', _co, 'Mushrooms', 'Setas', 0xFFF8F3E6, 0xFFEFE5CC, 0xFFB5523B, ['mushrooms', 'leaves']),
  _p('cottage-bread', _co, 'Bakery morning', 'Mañana de panadería', 0xFFFFF8EC, 0xFFF6E7CC, 0xFF9C6B3C, ['mug', 'flowers']),
  _p('cottage-meadow', _co, 'Cottage meadow', 'Prado de cabaña', 0xFFF1F7E7, 0xFFE2EED0, 0xFF7A9A4F, ['flowers', 'mushrooms']),
  _p('cottage-dusk', _co, 'Firefly dusk', 'Luciérnagas', 0xFF1E2416, 0xFF2A321F, 0xFFF4E285, ['mushrooms', 'sparkles']),
  // Academic
  _p('academic-library', _a, 'Old library', 'Biblioteca antigua', 0xFF2B2118, 0xFF3A2D20, 0xFFD6B77D, ['books', 'pencil']),
  _p('academic-study', _a, 'Study desk', 'Escritorio', 0xFFF6F1E7, 0xFFEAE1CF, 0xFF6B4F35, ['books', 'lines']),
  _p('academic-ink', _a, 'Ink and quill', 'Tinta y pluma', 0xFFF2EADB, 0xFFE4D7BE, 0xFF3D3428, ['pencil', 'vintage']),
  _p('academic-green', _a, 'Green lamp', 'Lámpara verde', 0xFF16241D, 0xFF1F3329, 0xFFB7D9A8, ['lamp', 'books']),
  // Retro
  _p('retro-sunset', _r, 'Retro sunset', 'Atardecer retro', 0xFFFFF1DD, 0xFFFFD9B0, 0xFFE4572E, ['sunset']),
  _p('retro-70s', _r, '70s waves', 'Ondas setenteras', 0xFFFFF6E5, 0xFFF7E3C0, 0xFFD97B29, ['waves', 'sun']),
  _p('retro-diner', _r, 'Diner', 'Cafetería retro', 0xFFE8F7F5, 0xFFCFEFEA, 0xFFE0475B, ['grid', 'hearts']),
  _p('retro-vapor', _r, 'Vapor', 'Vapor', 0xFFFCE7F3, 0xFFE0E7FF, 0xFF8B5CF6, ['sunset', 'shapes']),
  // Minimalist
  _p('minimal-line', _m, 'Single line', 'Una línea', 0xFFFAFAFA, 0xFFF4F4F5, 0xFFA1A1AA, ['stroke']),
  _p('minimal-dark', _m, 'Quiet dark', 'Oscuro sereno', 0xFF18181B, 0xFF1F1F23, 0xFF52525B, ['stroke']),
  _p('minimal-arc', _m, 'Soft arc', 'Arco suave', 0xFFF5F3FF, 0xFFEDE9FE, 0xFFA78BFA, ['shapes']),
  _p('minimal-sand', _m, 'Sand', 'Arena', 0xFFF5EFE6, 0xFFEDE4D6, 0xFFB8A58A, ['blobs']),
  // Seasonal
  _p('season-winter', _se, 'Snowfall', 'Nevada', 0xFFE8F1FB, 0xFFD5E5F7, 0xFFFFFFFF, ['snow', 'mountains']),
  _p('season-spring', _se, 'Cherry blossom', 'Flor de cerezo', 0xFFFFF0F5, 0xFFFCE1EC, 0xFFF29BBE, ['petals', 'leaves']),
  _p('season-summer', _se, 'Summer sun', 'Sol de verano', 0xFFFFFBEA, 0xFFFFEFB8, 0xFFF59E0B, ['sun', 'waves']),
  _p('season-autumn', _se, 'Pumpkin patch', 'Calabazas', 0xFFFFF3E2, 0xFFFDE0BC, 0xFFD9661F, ['pumpkin', 'fallleaves']),
  _p('season-holiday', _se, 'Winter night', 'Noche de invierno', 0xFF0F1E33, 0xFF15294A, 0xFFE2ECFF, ['snow', 'stars']),
  _p('season-shopping', _se, 'Shopping day', 'Día de compras', 0xFFFFF5EE, 0xFFFDE6D8, 0xFFDB7C5A, ['bag', 'sparkles']),
  // Abstract
  _p('abstract-shapes', _ab, 'Shapes', 'Formas', 0xFFFFFBF2, 0xFFF6EEDC, 0xFFE07A5F, ['shapes']),
  _p('abstract-blobs', _ab, 'Blobs', 'Manchas', 0xFFF0F4FF, 0xFFE2E9FF, 0xFF818CF8, ['blobs', 'shapes']),
  _p('abstract-night', _ab, 'Night shapes', 'Formas nocturnas', 0xFF151826, 0xFF1F2336, 0xFFF472B6, ['shapes', 'sparkles']),
  _p('abstract-terracotta', _ab, 'Terracotta', 'Terracota', 0xFFF8E9DE, 0xFFEFD5C3, 0xFFB5583A, ['blobs', 'stroke']),
  // Pixel art
  _p('pixel-hearts', _px, 'Pixel hearts', 'Corazones pixel', 0xFFFFEAF2, 0xFFFFD6E6, 0xFFE11D74, ['pixels', 'pixelheart']),
  _p('pixel-night', _px, 'Pixel night', 'Noche pixel', 0xFF14142B, 0xFF1D1D3D, 0xFF9AE6B4, ['pixels', 'stars']),
  _p('pixel-game', _px, 'Game screen', 'Pantalla de juego', 0xFF9BBC0F, 0xFF8BAC0F, 0xFF0F380F, ['pixels', 'pixelheart']),
  _p('pixel-sky', _px, 'Pixel sky', 'Cielo pixel', 0xFFDBEAFE, 0xFFBFDBFE, 0xFFFFFFFF, ['pixelclouds', 'pixels']),
];

final Map<String, NoteArtPreset> _byId = {for (final p in noteArtPresets) p.id: p};
NoteArtPreset? noteArtPreset(String? id) => id == null ? null : _byId[id];

// ─────────────────────────────── A note's look ───────────────────────────────

/// How one note's card looks. Every field is optional; an empty look is
/// the plain theme surface.
class CardLook {
  const CardLook({
    this.preset,
    this.adaptive = false,
    this.color,
    this.image,
    this.imageX = 0,
    this.imageY = 0,
    this.imageScale = 1,
    this.imageOpacity = 1,
    this.opacity = 1,
    this.overlay,
    this.overlayOpacity = 0,
    this.text,
    this.border,
    this.radius,
    this.accent,
    this.decorations = true,
  });

  /// Meta key the look is saved under.
  static const key = 'look';

  final String? preset;

  /// Draw the preset's illustration in the theme's colours instead of its own.
  final bool adaptive;
  final int? color;
  final String? image;
  final double imageX, imageY, imageScale, imageOpacity;

  /// Background opacity (0.2–1).
  final double opacity;
  final int? overlay;
  final double overlayOpacity;
  final int? text;
  final int? border;
  final double? radius;
  final int? accent;

  /// Show the illustration (turn off to keep only the colours).
  final bool decorations;

  bool get isEmpty => toJson().isEmpty;

  factory CardLook.fromJson(Object? j) {
    if (j is! Map) return const CardLook();
    double d(String k, double def) => (j[k] as num?)?.toDouble() ?? def;
    int? i(String k) => (j[k] as num?)?.toInt();
    return CardLook(
      preset: j['p'] as String?,
      adaptive: j['ad'] == true,
      color: i('c'),
      image: j['img'] as String?,
      imageX: d('ix', 0).clamp(-1, 1),
      imageY: d('iy', 0).clamp(-1, 1),
      imageScale: d('is', 1).clamp(1, 3),
      imageOpacity: d('io', 1).clamp(0, 1),
      opacity: d('o', 1).clamp(0.2, 1),
      overlay: i('ov'),
      overlayOpacity: d('oo', 0).clamp(0, 0.9),
      text: i('t'),
      border: i('b'),
      radius: (j['r'] as num?)?.toDouble().clamp(0, 32),
      accent: i('a'),
      decorations: j['d'] != false,
    );
  }

  Map<String, Object?> toJson() => {
    'p': ?preset,
    if (adaptive) 'ad': true,
    'c': ?color,
    'img': ?image,
    if (imageX != 0) 'ix': imageX,
    if (imageY != 0) 'iy': imageY,
    if (imageScale != 1) 'is': imageScale,
    if (imageOpacity != 1) 'io': imageOpacity,
    if (opacity != 1) 'o': opacity,
    'ov': ?overlay,
    if (overlayOpacity != 0) 'oo': overlayOpacity,
    't': ?text,
    'b': ?border,
    'r': ?radius,
    'a': ?accent,
    if (!decorations) 'd': false,
  };

  CardLook copyWith({
    Object? preset = _keep,
    bool? adaptive,
    Object? color = _keep,
    Object? image = _keep,
    double? imageX,
    double? imageY,
    double? imageScale,
    double? imageOpacity,
    double? opacity,
    Object? overlay = _keep,
    double? overlayOpacity,
    Object? text = _keep,
    Object? border = _keep,
    Object? radius = _keep,
    Object? accent = _keep,
    bool? decorations,
  }) => CardLook(
    preset: preset == _keep ? this.preset : preset as String?,
    adaptive: adaptive ?? this.adaptive,
    color: color == _keep ? this.color : color as int?,
    image: image == _keep ? this.image : image as String?,
    imageX: imageX ?? this.imageX,
    imageY: imageY ?? this.imageY,
    imageScale: imageScale ?? this.imageScale,
    imageOpacity: imageOpacity ?? this.imageOpacity,
    opacity: opacity ?? this.opacity,
    overlay: overlay == _keep ? this.overlay : overlay as int?,
    overlayOpacity: overlayOpacity ?? this.overlayOpacity,
    text: text == _keep ? this.text : text as int?,
    border: border == _keep ? this.border : border as int?,
    radius: radius == _keep ? this.radius : radius as double?,
    accent: accent == _keep ? this.accent : accent as int?,
    decorations: decorations ?? this.decorations,
  );

  @override
  bool operator ==(Object other) => other is CardLook && _mapEq(toJson(), other.toJson());

  @override
  int get hashCode => Object.hashAllUnordered(toJson().entries.map((e) => Object.hash(e.key, e.value)));
}

const _keep = Object();

bool _mapEq(Map<String, Object?> a, Map<String, Object?> b) {
  if (a.length != b.length) return false;
  for (final e in a.entries) {
    if (b[e.key] != e.value) return false;
  }
  return true;
}

/// Colours a card actually uses, worked out from a look and the theme.
class ResolvedLook {
  const ResolvedLook({
    required this.top,
    required this.bottom,
    required this.ink,
    required this.text,
    required this.subtle,
    required this.border,
    required this.accent,
    required this.motifs,
    required this.image,
    required this.look,
    required this.plain,
  });
  final Color top, bottom, ink, text, subtle, accent;
  final Color? border;
  final List<String> motifs;
  final String? image;
  final CardLook look;

  /// Nothing but the theme surface.
  final bool plain;

  /// [authorAccent] is used when the note has no accent of its own and
  /// accent inheritance is on. [decorations] is the global switch.
  factory ResolvedLook.of(ThemeData theme, CardLook look, {Color? authorAccent, bool decorations = true, Color? surface}) {
    final cs = theme.colorScheme;
    // A see-through theme makes plain note cards see-through too.
    final base = lookFill(theme, surface ?? cs.surfaceContainerHigh);
    final preset = noteArtPreset(look.preset);
    Color top, bottom, ink;
    if (preset != null && !look.adaptive) {
      top = Color(preset.top);
      bottom = Color(preset.bottom);
      ink = Color(preset.ink);
    } else if (preset != null) {
      // Theme-adaptive: the theme's surface with the illustration in the accent.
      top = base;
      bottom = Color.alphaBlend(cs.primary.withValues(alpha: 0.10), base);
      ink = cs.primary;
    } else {
      top = bottom = base;
      ink = cs.primary;
    }
    if (look.color != null) {
      final c = Color(look.color!);
      top = c;
      bottom = preset == null ? c : Color.lerp(c, bottom, 0.35)!;
    }
    if (look.opacity < 1) {
      top = Color.alphaBlend(top.withValues(alpha: look.opacity), base);
      bottom = Color.alphaBlend(bottom.withValues(alpha: look.opacity), base);
    }
    if (look.overlay != null && look.overlayOpacity > 0) {
      final o = Color(look.overlay!).withValues(alpha: look.overlayOpacity);
      top = Color.alphaBlend(o, top);
      bottom = Color.alphaBlend(o, bottom);
    }
    final mid = Color.lerp(top, bottom, 0.5)!;
    final dark = ThemeData.estimateBrightnessForColor(mid) == Brightness.dark;
    final plainBg = preset == null && look.color == null && look.image == null;
    final text = look.text != null ? Color(look.text!) : (plainBg ? cs.onSurface : (dark ? Colors.white : const Color(0xFF1C1B1F)));
    final subtle = plainBg && look.text == null ? cs.onSurfaceVariant : text.withValues(alpha: 0.72);
    final accent = look.accent != null ? Color(look.accent!) : (authorAccent ?? (plainBg ? cs.primary : ink));
    return ResolvedLook(
      top: top,
      bottom: bottom,
      ink: ink,
      text: text,
      subtle: subtle,
      border: look.border != null ? Color(look.border!) : null,
      accent: accent,
      motifs: decorations && look.decorations && preset != null ? preset.motifs : const [],
      image: decorations ? look.image : null,
      look: look,
      plain: plainBg && look.border == null && look.accent == null,
    );
  }
}

// ─────────────────────────────── Painting ───────────────────────────────

/// Paints a preset's illustration. Static: it only repaints when the
/// motifs or colour change, and callers wrap it in a RepaintBoundary.
class NoteArtPainter extends CustomPainter {
  const NoteArtPainter({required this.motifs, required this.ink, this.seed = 7, this.detail = 1});
  final List<String> motifs;
  final Color ink;
  final int seed;

  /// 0–1. Low detail skips gradients and halves particle counts.
  final double detail;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rnd = math.Random(seed);
    for (final m in motifs) {
      _motifs[m]?.call(canvas, size, ink, rnd, detail);
    }
  }

  @override
  bool shouldRepaint(NoteArtPainter old) => old.ink != ink || old.seed != seed || old.detail != detail || !_listEq(old.motifs, motifs);
}

bool _listEq(List<String> a, List<String> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

typedef _Motif = void Function(Canvas c, Size s, Color ink, math.Random r, double detail);

Paint _fill(Color c, double a) => Paint()..color = c.withValues(alpha: a);
Paint _line(Color c, double a, double w) => Paint()
  ..color = c.withValues(alpha: a)
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round;

/// Scale for a card: small cards get small drawings.
double _k(Size s) => (math.min(s.width, s.height * 1.3) / 170).clamp(0.55, 1.5);

void _star4(Canvas c, Offset o, double r, Paint p) {
  final path = Path()
    ..moveTo(o.dx, o.dy - r)
    ..quadraticBezierTo(o.dx, o.dy, o.dx + r, o.dy)
    ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy + r)
    ..quadraticBezierTo(o.dx, o.dy, o.dx - r, o.dy)
    ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy - r);
  c.drawPath(path, p);
}

void _cloud(Canvas c, Offset o, double w, Paint p) {
  final h = w * 0.34;
  final path = Path()
    ..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(o.dx, o.dy + h * 0.45, w, h * 0.55), Radius.circular(h * 0.3)))
    ..addOval(Rect.fromCircle(center: Offset(o.dx + w * 0.3, o.dy + h * 0.55), radius: h * 0.42))
    ..addOval(Rect.fromCircle(center: Offset(o.dx + w * 0.58, o.dy + h * 0.42), radius: h * 0.55));
  c.drawPath(path, p);
}

void _heart(Canvas c, Offset o, double r, Paint p) {
  final path = Path()
    ..moveTo(o.dx, o.dy + r * 0.9)
    ..cubicTo(o.dx - r * 1.4, o.dy - r * 0.1, o.dx - r * 0.6, o.dy - r * 1.1, o.dx, o.dy - r * 0.35)
    ..cubicTo(o.dx + r * 0.6, o.dy - r * 1.1, o.dx + r * 1.4, o.dy - r * 0.1, o.dx, o.dy + r * 0.9)
    ..close();
  c.drawPath(path, p);
}

void _leaf(Canvas c, Offset o, double len, double angle, Paint p) {
  c.save();
  c.translate(o.dx, o.dy);
  c.rotate(angle);
  final path = Path()
    ..moveTo(0, 0)
    ..quadraticBezierTo(len * 0.5, -len * 0.32, len, 0)
    ..quadraticBezierTo(len * 0.5, len * 0.32, 0, 0);
  c.drawPath(path, p);
  c.restore();
}

Paint _glow(Color ink, Offset o, double rad, double a) =>
    Paint()..shader = RadialGradient(colors: [ink.withValues(alpha: a), ink.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: o, radius: rad));

final Map<String, _Motif> _motifs = {
  'moon': (c, s, ink, r, d) {
    final k = _k(s);
    final o = Offset(s.width - 30 * k, 28 * k), rad = 15 * k;
    final moon = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: o, radius: rad)),
      Path()..addOval(Rect.fromCircle(center: o.translate(rad * 0.55, -rad * 0.35), radius: rad * 0.9)),
    );
    if (d > 0.5) c.drawCircle(o, rad * 1.9, _fill(ink, 0.07));
    c.drawPath(moon, _fill(ink, 0.85));
  },
  'stars': (c, s, ink, r, d) {
    final k = _k(s);
    final n = (10 * d).round() + 4;
    for (var i = 0; i < n; i++) {
      final o = Offset(s.width * (0.35 + r.nextDouble() * 0.63), s.height * (0.05 + r.nextDouble() * 0.9));
      if (r.nextBool()) {
        _star4(c, o, (2.5 + r.nextDouble() * 3) * k, _fill(ink, 0.35 + r.nextDouble() * 0.4));
      } else {
        c.drawCircle(o, (0.8 + r.nextDouble()) * k, _fill(ink, 0.5));
      }
    }
  },
  'deepstars': (c, s, ink, r, d) {
    final n = (40 * d).round() + 10;
    for (var i = 0; i < n; i++) {
      c.drawCircle(Offset(r.nextDouble() * s.width, r.nextDouble() * s.height), 0.5 + r.nextDouble() * 1.1, _fill(ink, 0.2 + r.nextDouble() * 0.6));
    }
  },
  'sparkles': (c, s, ink, r, d) {
    final k = _k(s);
    for (var i = 0; i < 5; i++) {
      _star4(c, Offset(s.width * (0.5 + r.nextDouble() * 0.46), s.height * (0.3 + r.nextDouble() * 0.66)), (3 + r.nextDouble() * 4) * k, _fill(ink, 0.55));
    }
  },
  'clouds': (c, s, ink, r, d) {
    final k = _k(s);
    _cloud(c, Offset(-14 * k, s.height - 30 * k), 88 * k, _fill(ink, 0.30));
    _cloud(c, Offset(s.width - 70 * k, s.height - 24 * k), 84 * k, _fill(ink, 0.42));
  },
  'constellation': (c, s, ink, r, d) {
    final k = _k(s);
    final pts = [for (var i = 0; i < 6; i++) Offset(s.width - (16 + r.nextDouble() * 80) * k, (14 + i * 15 + r.nextDouble() * 10) * k)];
    final p = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final o in pts.skip(1)) {
      p.lineTo(o.dx, o.dy);
    }
    c.drawPath(p, _line(ink, 0.35, 0.8));
    for (final o in pts) {
      c.drawCircle(o, 2.2 * k, _fill(ink, 0.85));
    }
  },
  'nebula': (c, s, ink, r, d) {
    for (var i = 0; i < 3; i++) {
      final o = Offset(s.width * (0.55 + r.nextDouble() * 0.45), s.height * (0.45 + r.nextDouble() * 0.55));
      final rad = s.shortestSide * (0.35 + r.nextDouble() * 0.3);
      c.drawCircle(o, rad, d > 0.5 ? _glow(ink, o, rad, 0.28) : _fill(ink, 0.10));
    }
  },
  'planet': (c, s, ink, r, d) {
    final k = _k(s);
    final o = Offset(s.width - 34 * k, s.height - 34 * k);
    c.drawCircle(o, 17 * k, _fill(ink, 0.75));
    c.save();
    c.translate(o.dx, o.dy);
    c.rotate(-0.35);
    c.drawOval(Rect.fromCenter(center: Offset.zero, width: 58 * k, height: 15 * k), _line(ink, 0.7, 2 * k));
    c.restore();
  },
  'shooting': (c, s, ink, r, d) {
    final k = _k(s);
    final head = Offset(s.width - 26 * k, 22 * k);
    final tail = head.translate(-70 * k, 34 * k);
    final paint = Paint()
      ..strokeWidth = 2 * k
      ..strokeCap = StrokeCap.round
      ..shader = LinearGradient(colors: [ink.withValues(alpha: 0), ink.withValues(alpha: 0.85)]).createShader(Rect.fromPoints(tail, head));
    c.drawLine(tail, head, paint);
    _star4(c, head, 5 * k, _fill(ink, 0.95));
  },
  'aurora': (c, s, ink, r, d) {
    for (var b = 0; b < 2; b++) {
      final y0 = s.height * (0.18 + b * 0.16);
      final p = Path()..moveTo(0, y0);
      for (var x = 0.0; x <= s.width; x += 8) {
        p.lineTo(x, y0 + math.sin(x / s.width * math.pi * 2 + b) * 10);
      }
      p
        ..lineTo(s.width, y0 + 36)
        ..lineTo(0, y0 + 36)
        ..close();
      c.drawPath(p, _fill(ink, 0.13 - b * 0.04));
    }
  },
  'window': (c, s, ink, r, d) {
    final k = _k(s);
    final rect = Rect.fromLTWH(s.width - 66 * k, s.height - 82 * k, 50 * k, 64 * k);
    final rr = RRect.fromRectAndCorners(rect, topLeft: Radius.circular(24 * k), topRight: Radius.circular(24 * k));
    c.drawRRect(rr, _fill(ink, 0.10));
    c.drawRRect(rr, _line(ink, 0.5, 2 * k));
    c.drawLine(Offset(rect.center.dx, rect.top + 4 * k), Offset(rect.center.dx, rect.bottom), _line(ink, 0.5, 1.6 * k));
    c.drawLine(Offset(rect.left, rect.center.dy + 6 * k), Offset(rect.right, rect.center.dy + 6 * k), _line(ink, 0.5, 1.6 * k));
  },
  'drops': (c, s, ink, r, d) {
    final k = _k(s);
    for (var i = 0; i < (14 * d).round() + 4; i++) {
      final o = Offset(s.width * (0.3 + r.nextDouble() * 0.7), s.height * r.nextDouble());
      c.drawLine(o, o.translate(-2 * k, 7 * k), _line(ink, 0.3, 1.1 * k));
    }
  },
  'books': (c, s, ink, r, d) {
    final k = _k(s);
    var x = s.width - 92 * k;
    final shelf = s.height - 6 * k;
    for (var i = 0; i < 6; i++) {
      final w = (9 + r.nextDouble() * 6) * k, h = (30 + r.nextDouble() * 22) * k;
      c.save();
      if (i == 4) {
        c.translate(x, shelf);
        c.rotate(0.22);
        c.translate(-x, -shelf);
      }
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, shelf - h, w, h), Radius.circular(2 * k)), _fill(ink, 0.35 + (i % 3) * 0.18));
      c.drawLine(Offset(x + 2 * k, shelf - h * 0.75), Offset(x + w - 2 * k, shelf - h * 0.75), _line(ink, 0.5, 1 * k));
      c.restore();
      x += w + 1.5 * k;
    }
    c.drawLine(Offset(s.width - 100 * k, shelf + 1), Offset(s.width - 4 * k, shelf + 1), _line(ink, 0.6, 2 * k));
  },
  'lamp': (c, s, ink, r, d) {
    final k = _k(s);
    final o = Offset(s.width - 34 * k, 34 * k);
    final g = o.translate(0, 14 * k);
    c.drawCircle(g, 46 * k, d > 0.5 ? _glow(ink, g, 46 * k, 0.3) : _fill(ink, 0.08));
    c.drawLine(Offset(o.dx, 0), Offset(o.dx, o.dy - 10 * k), _line(ink, 0.6, 1.2 * k));
    final shade = Path()
      ..moveTo(o.dx - 7 * k, o.dy - 10 * k)
      ..lineTo(o.dx + 7 * k, o.dy - 10 * k)
      ..lineTo(o.dx + 15 * k, o.dy + 4 * k)
      ..lineTo(o.dx - 15 * k, o.dy + 4 * k)
      ..close();
    c.drawPath(shade, _fill(ink, 0.85));
    c.drawCircle(o.translate(0, 8 * k), 3.5 * k, _fill(ink, 0.95));
  },
  'mug': (c, s, ink, r, d) {
    final k = _k(s);
    final base = Offset(s.width - 48 * k, s.height - 14 * k);
    c.drawRRect(RRect.fromRectAndCorners(Rect.fromLTWH(base.dx, base.dy - 28 * k, 28 * k, 28 * k), bottomLeft: Radius.circular(7 * k), bottomRight: Radius.circular(7 * k)), _fill(ink, 0.7));
    c.drawArc(Rect.fromLTWH(base.dx + 22 * k, base.dy - 23 * k, 14 * k, 14 * k), -math.pi / 2, math.pi, false, _line(ink, 0.7, 3 * k));
    for (var i = 0; i < 2; i++) {
      final x = base.dx + (9 + i * 10) * k;
      final p = Path()
        ..moveTo(x, base.dy - 33 * k)
        ..cubicTo(x - 5 * k, base.dy - 39 * k, x + 5 * k, base.dy - 43 * k, x, base.dy - 50 * k);
      c.drawPath(p, _line(ink, 0.45, 1.6 * k));
    }
  },
  'bed': (c, s, ink, r, d) {
    final k = _k(s);
    final y = s.height - 12 * k;
    final x = s.width - 104 * k;
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y - 40 * k, 8 * k, 40 * k), Radius.circular(3 * k)), _fill(ink, 0.6));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x + 6 * k, y - 20 * k, 92 * k, 16 * k), Radius.circular(5 * k)), _fill(ink, 0.45));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x + 10 * k, y - 29 * k, 22 * k, 11 * k), Radius.circular(5 * k)), _fill(ink, 0.7));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x + 34 * k, y - 26 * k, 62 * k, 10 * k), Radius.circular(5 * k)), _fill(ink, 0.3));
  },
  'blanket': (c, s, ink, r, d) {
    final k = _k(s);
    final top = s.height - 30 * k;
    final p = Path()..moveTo(0, top);
    for (var x = 0.0; x <= s.width; x += 6) {
      p.lineTo(x, top + math.sin(x / 22) * 4 * k);
    }
    p
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    c.drawPath(p, _fill(ink, 0.18));
    for (var x = 8 * k; x < s.width; x += 18 * k) {
      c.drawLine(Offset(x, top + 6 * k), Offset(x, s.height), _line(ink, 0.18, 4 * k));
    }
  },
  'bear': (c, s, ink, r, d) {
    final k = _k(s);
    final o = Offset(s.width - 34 * k, s.height - 26 * k);
    c.drawCircle(o.translate(-14 * k, -14 * k), 8 * k, _fill(ink, 0.7));
    c.drawCircle(o.translate(14 * k, -14 * k), 8 * k, _fill(ink, 0.7));
    c.drawCircle(o, 19 * k, _fill(ink, 0.75));
    c.drawOval(Rect.fromCenter(center: o.translate(0, 6 * k), width: 16 * k, height: 11 * k), _fill(Colors.white, 0.6));
    c.drawCircle(o.translate(-7 * k, -4 * k), 2 * k, _fill(Colors.black, 0.75));
    c.drawCircle(o.translate(7 * k, -4 * k), 2 * k, _fill(Colors.black, 0.75));
    c.drawCircle(o.translate(0, 4 * k), 2.2 * k, _fill(Colors.black, 0.75));
  },
  'cat': (c, s, ink, r, d) {
    final k = _k(s);
    final o = Offset(s.width - 34 * k, s.height - 24 * k);
    final ears = Path()
      ..moveTo(o.dx - 17 * k, o.dy - 6 * k)
      ..lineTo(o.dx - 14 * k, o.dy - 26 * k)
      ..lineTo(o.dx - 3 * k, o.dy - 14 * k)
      ..close()
      ..moveTo(o.dx + 17 * k, o.dy - 6 * k)
      ..lineTo(o.dx + 14 * k, o.dy - 26 * k)
      ..lineTo(o.dx + 3 * k, o.dy - 14 * k)
      ..close();
    c.drawPath(ears, _fill(ink, 0.75));
    c.drawOval(Rect.fromCenter(center: o, width: 40 * k, height: 32 * k), _fill(ink, 0.75));
    c.drawCircle(o.translate(-7 * k, -2 * k), 2 * k, _fill(Colors.black, 0.7));
    c.drawCircle(o.translate(7 * k, -2 * k), 2 * k, _fill(Colors.black, 0.7));
    c.drawCircle(o.translate(-12 * k, 5 * k), 3 * k, _fill(Colors.pink, 0.35));
    c.drawCircle(o.translate(12 * k, 5 * k), 3 * k, _fill(Colors.pink, 0.35));
  },
  'flowers': (c, s, ink, r, d) {
    final k = _k(s);
    for (var i = 0; i < 5; i++) {
      final x = s.width - (14 + i * 19 + r.nextDouble() * 6) * k;
      final h = (26 + r.nextDouble() * 30) * k;
      final top = Offset(x + (r.nextDouble() - 0.5) * 8 * k, s.height - h);
      c.drawLine(Offset(x, s.height), top, _line(ink, 0.45, 1.3 * k));
      _leaf(c, Offset(x, s.height - h * 0.4), 9 * k, -0.6 - r.nextDouble(), _fill(ink, 0.35));
      for (var p = 0; p < 5; p++) {
        final a = p / 5 * math.pi * 2;
        c.drawCircle(top + Offset(math.cos(a), math.sin(a)) * 4 * k, 3.2 * k, _fill(ink, 0.6));
      }
      c.drawCircle(top, 2.4 * k, _fill(Colors.amber, 0.85));
    }
  },
  'trees': (c, s, ink, r, d) {
    final k = _k(s);
    for (var i = 0; i < 6; i++) {
      final x = s.width - (12 + i * 22) * k;
      final h = (34 + r.nextDouble() * 26) * k;
      final p = Path()
        ..moveTo(x, s.height - h)
        ..lineTo(x + 12 * k, s.height)
        ..lineTo(x - 12 * k, s.height)
        ..close();
      c.drawPath(p, _fill(ink, 0.25 + (i % 3) * 0.15));
    }
  },
  'leaves': (c, s, ink, r, d) {
    final k = _k(s);
    final o = Offset(s.width + 4 * k, s.height + 4 * k);
    for (var i = 0; i < 7; i++) {
      _leaf(c, o, (40 + r.nextDouble() * 26) * k, math.pi + 0.15 + i * 0.2, _fill(ink, 0.22 + r.nextDouble() * 0.25));
    }
  },
  'plant': (c, s, ink, r, d) {
    final k = _k(s);
    final base = Offset(s.width - 30 * k, s.height - 8 * k);
    final pot = Path()
      ..moveTo(base.dx - 12 * k, base.dy - 20 * k)
      ..lineTo(base.dx + 12 * k, base.dy - 20 * k)
      ..lineTo(base.dx + 9 * k, base.dy)
      ..lineTo(base.dx - 9 * k, base.dy)
      ..close();
    for (var i = 0; i < 5; i++) {
      _leaf(c, base.translate(0, -20 * k), (18 + r.nextDouble() * 10) * k, -math.pi / 2 + (i - 2) * 0.45, _fill(ink, 0.55));
    }
    c.drawPath(pot, _fill(ink, 0.8));
  },
  'mountains': (c, s, ink, r, d) {
    final k = _k(s);
    final back = Path()
      ..moveTo(s.width * 0.25, s.height)
      ..lineTo(s.width - 70 * k, s.height - 62 * k)
      ..lineTo(s.width - 40 * k, s.height - 40 * k)
      ..lineTo(s.width - 18 * k, s.height - 56 * k)
      ..lineTo(s.width, s.height - 44 * k)
      ..lineTo(s.width, s.height)
      ..close();
    c.drawPath(back, _fill(ink, 0.22));
    final front = Path()
      ..moveTo(s.width * 0.4, s.height)
      ..lineTo(s.width - 46 * k, s.height - 34 * k)
      ..lineTo(s.width, s.height - 12 * k)
      ..lineTo(s.width, s.height)
      ..close();
    c.drawPath(front, _fill(ink, 0.4));
  },
  'waves': (c, s, ink, r, d) {
    final k = _k(s);
    for (var b = 0; b < 3; b++) {
      final y0 = s.height - (30 - b * 9) * k;
      final p = Path()..moveTo(0, y0);
      for (var x = 0.0; x <= s.width; x += 5) {
        p.lineTo(x, y0 + math.sin(x / (16 * k) + b * 1.3) * 3.5 * k);
      }
      p
        ..lineTo(s.width, s.height)
        ..lineTo(0, s.height)
        ..close();
      c.drawPath(p, _fill(ink, 0.14 + b * 0.1));
    }
  },
  'sun': (c, s, ink, r, d) {
    final k = _k(s);
    final o = Offset(s.width - 28 * k, 26 * k);
    c.drawCircle(o, 11 * k, _fill(ink, 0.8));
    for (var i = 0; i < 8; i++) {
      final v = Offset(math.cos(i / 8 * math.pi * 2), math.sin(i / 8 * math.pi * 2));
      c.drawLine(o + v * (16 * k), o + v * (21 * k), _line(ink, 0.6, 2 * k));
    }
  },
  'fallleaves': (c, s, ink, r, d) {
    final k = _k(s);
    for (var i = 0; i < 9; i++) {
      _leaf(c, Offset(s.width * (0.35 + r.nextDouble() * 0.62), s.height * (0.25 + r.nextDouble() * 0.72)), (9 + r.nextDouble() * 7) * k, r.nextDouble() * math.pi * 2, _fill(ink, 0.35 + r.nextDouble() * 0.35));
    }
  },
  'blobs': (c, s, ink, r, d) {
    for (var i = 0; i < 4; i++) {
      c.drawOval(
        Rect.fromCenter(center: Offset(s.width * (0.45 + r.nextDouble() * 0.55), s.height * (0.5 + r.nextDouble() * 0.5)), width: s.shortestSide * (0.4 + r.nextDouble() * 0.4), height: s.shortestSide * (0.25 + r.nextDouble() * 0.3)),
        _fill(ink, 0.10 + r.nextDouble() * 0.08),
      );
    }
  },
  'grid': (c, s, ink, r, d) {
    final p = _line(ink, 0.22, 0.6);
    for (var x = 12.0; x < s.width; x += 14) {
      c.drawLine(Offset(x, 0), Offset(x, s.height), p);
    }
    for (var y = 12.0; y < s.height; y += 14) {
      c.drawLine(Offset(0, y), Offset(s.width, y), p);
    }
  },
  'lines': (c, s, ink, r, d) {
    final p = _line(ink, 0.4, 0.7);
    for (var y = 30.0; y < s.height; y += 18) {
      c.drawLine(Offset(0, y), Offset(s.width, y), p);
    }
    c.drawLine(const Offset(10, 0), Offset(10, s.height), _line(const Color(0xFFE57373), 0.6, 1));
  },
  'dots': (c, s, ink, r, d) {
    final p = _fill(ink, 0.35);
    for (var x = 10.0; x < s.width; x += 14) {
      for (var y = 10.0; y < s.height; y += 14) {
        c.drawCircle(Offset(x, y), 0.9, p);
      }
    }
  },
  'fold': (c, s, ink, r, d) {
    final f = 22 * _k(s);
    final p = Path()
      ..moveTo(s.width - f, s.height)
      ..lineTo(s.width, s.height - f)
      ..lineTo(s.width - f, s.height - f)
      ..close();
    c.drawPath(p, _fill(ink, 0.35));
  },
  'vintage': (c, s, ink, r, d) {
    c.drawRect(Rect.fromLTWH(5, 5, s.width - 10, s.height - 10), _line(ink, 0.3, 1));
    for (var i = 0; i < 3; i++) {
      c.drawCircle(Offset(s.width * (0.5 + r.nextDouble() * 0.5), s.height * (0.4 + r.nextDouble() * 0.6)), 10 + r.nextDouble() * 18, _fill(ink, 0.06));
    }
  },
  'washi': (c, s, ink, r, d) {
    final k = _k(s);
    c.save();
    c.translate(s.width - 40 * k, 4 * k);
    c.rotate(0.5);
    final rect = Rect.fromLTWH(-24 * k, -7 * k, 58 * k, 15 * k);
    c.drawRect(rect, _fill(ink, 0.5));
    for (var x = rect.left + 4 * k; x < rect.right; x += 8 * k) {
      c.drawLine(Offset(x, rect.top), Offset(x - 4 * k, rect.bottom), _line(Colors.white, 0.4, 2 * k));
    }
    c.restore();
  },
  'torn': (c, s, ink, r, d) {
    final k = _k(s);
    final y = s.height - 14 * k;
    final p = Path()
      ..moveTo(0, s.height)
      ..lineTo(0, y);
    var x = 0.0;
    while (x < s.width) {
      x += 6 * k;
      p.lineTo(x, y + (r.nextDouble() - 0.5) * 7 * k);
    }
    p
      ..lineTo(s.width, s.height)
      ..close();
    c.drawPath(p, _fill(ink, 0.25));
  },
  'stroke': (c, s, ink, r, d) {
    final k = _k(s);
    final p = Path()
      ..moveTo(s.width * 0.45, s.height - 16 * k)
      ..cubicTo(s.width * 0.6, s.height - 34 * k, s.width * 0.8, s.height - 4 * k, s.width - 12 * k, s.height - 26 * k);
    c.drawPath(p, _line(ink, 0.5, 2 * k));
  },
  'hearts': (c, s, ink, r, d) {
    final k = _k(s);
    for (var i = 0; i < 6; i++) {
      _heart(c, Offset(s.width * (0.45 + r.nextDouble() * 0.5), s.height * (0.3 + r.nextDouble() * 0.65)), (4 + r.nextDouble() * 5) * k, _fill(ink, 0.35 + r.nextDouble() * 0.4));
    }
  },
  'bats': (c, s, ink, r, d) {
    final k = _k(s);
    for (var i = 0; i < 3; i++) {
      final o = Offset(s.width - (50 + i * 22 + r.nextDouble() * 10) * k, (40 + r.nextDouble() * 34) * k);
      final w = (9 + r.nextDouble() * 4) * k;
      final p = Path()
        ..moveTo(o.dx, o.dy)
        ..quadraticBezierTo(o.dx - w * 0.5, o.dy - w * 0.6, o.dx - w, o.dy - w * 0.2)
        ..quadraticBezierTo(o.dx - w * 0.6, o.dy, o.dx - w * 0.5, o.dy + w * 0.2)
        ..quadraticBezierTo(o.dx - w * 0.2, o.dy, o.dx, o.dy + w * 0.3)
        ..quadraticBezierTo(o.dx + w * 0.2, o.dy, o.dx + w * 0.5, o.dy + w * 0.2)
        ..quadraticBezierTo(o.dx + w * 0.6, o.dy, o.dx + w, o.dy - w * 0.2)
        ..quadraticBezierTo(o.dx + w * 0.5, o.dy - w * 0.6, o.dx, o.dy)
        ..close();
      c.drawPath(p, _fill(ink, 0.7));
    }
  },
  'cobweb': (c, s, ink, r, d) {
    final k = _k(s);
    final o = Offset(s.width, 0);
    final p = _line(ink, 0.35, 0.8);
    Offset at(int i, double len) {
      final a = math.pi / 2 + i / 5 * math.pi / 2;
      return o + Offset(math.cos(a), math.sin(a)) * len;
    }

    for (var i = 0; i <= 5; i++) {
      c.drawLine(o, at(i, 70 * k), p);
    }
    for (var ring = 1; ring <= 4; ring++) {
      final path = Path();
      for (var i = 0; i <= 5; i++) {
        final pt = at(i, ring * 16 * k);
        i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
      }
      c.drawPath(path, p);
    }
  },
  'splatter': (c, s, ink, r, d) {
    final o = Offset(s.width * 0.8, s.height * 0.75);
    for (var i = 0; i < 16; i++) {
      final a = r.nextDouble() * math.pi * 2, dist = r.nextDouble() * s.shortestSide * 0.35;
      c.drawCircle(o + Offset(math.cos(a), math.sin(a)) * dist, 1 + r.nextDouble() * 5, _fill(ink, 0.2 + r.nextDouble() * 0.3));
    }
  },
  'scratches': (c, s, ink, r, d) {
    for (var i = 0; i < 10; i++) {
      final o = Offset(r.nextDouble() * s.width, r.nextDouble() * s.height);
      c.drawLine(o, o.translate(8 + r.nextDouble() * 20, -2 + r.nextDouble() * 4), _line(ink, 0.12, 0.7));
    }
  },
  'circuit': (c, s, ink, r, d) {
    final k = _k(s);
    final p = _line(ink, 0.45, 1.2 * k);
    for (var i = 0; i < 4; i++) {
      final y = s.height - (12 + i * 13) * k;
      final x0 = s.width - (20 + r.nextDouble() * 60) * k;
      final path = Path()
        ..moveTo(s.width, y)
        ..lineTo(x0 + 16 * k, y)
        ..lineTo(x0, y - 10 * k);
      c.drawPath(path, p);
      c.drawCircle(Offset(x0, y - 10 * k), 2.6 * k, _fill(ink, 0.8));
    }
  },
  'neongrid': (c, s, ink, r, d) {
    final horizon = s.height * 0.62;
    final p = _line(ink, 0.45, 0.9);
    for (var i = 0; i < 6; i++) {
      final t = i / 6;
      final y = horizon + (s.height - horizon) * t * t;
      c.drawLine(Offset(0, y), Offset(s.width, y), p);
    }
    for (var i = -6; i <= 6; i++) {
      c.drawLine(Offset(s.width / 2 + i * 6, horizon), Offset(s.width / 2 + i * s.width / 5, s.height), p);
    }
  },
  'sunset': (c, s, ink, r, d) {
    final k = _k(s);
    final o = Offset(s.width - 40 * k, s.height - 18 * k);
    // The sun in slices, with gaps that widen towards the horizon.
    final clip = Path()..addRect(Rect.fromLTRB(0, 0, s.width, o.dy - 26 * k));
    var y = o.dy - 26 * k;
    for (var i = 0; i < 4; i++) {
      final gap = (1 + i * 0.6) * k;
      final band = (7 - i) * k;
      clip.addRect(Rect.fromLTRB(0, y + gap, s.width, math.min(o.dy, y + gap + band)));
      y += gap + band;
    }
    c.save();
    c.clipPath(clip);
    c.drawCircle(o, 28 * k, _fill(ink, 0.8));
    c.restore();
    c.drawLine(Offset(s.width * 0.4, o.dy), Offset(s.width, o.dy), _line(ink, 0.6, 1.5 * k));
  },
  'shapes': (c, s, ink, r, d) {
    final k = _k(s);
    c.drawCircle(Offset(s.width - 26 * k, s.height - 30 * k), 16 * k, _fill(ink, 0.35));
    final tri = Path()
      ..moveTo(s.width - 70 * k, s.height - 8 * k)
      ..lineTo(s.width - 52 * k, s.height - 40 * k)
      ..lineTo(s.width - 34 * k, s.height - 8 * k)
      ..close();
    c.drawPath(tri, _fill(ink, 0.25));
    final sq = Path();
    for (var x = 0.0; x < 40 * k; x += 2) {
      final pt = Offset(s.width - 60 * k + x, 24 * k + math.sin(x / (4 * k)) * 4 * k);
      x == 0 ? sq.moveTo(pt.dx, pt.dy) : sq.lineTo(pt.dx, pt.dy);
    }
    c.drawPath(sq, _line(ink, 0.5, 2 * k));
  },
  'pixels': (c, s, ink, r, d) {
    final b = 6 * _k(s);
    // A pixel staircase in the corner.
    for (var col = 0; col < 6; col++) {
      for (var row = 0; row <= col; row++) {
        c.drawRect(Rect.fromLTWH(s.width - (6 - col) * b, s.height - (row + 1) * b, b - 1, b - 1), _fill(ink, 0.15 + row * 0.08));
      }
    }
  },
  'pixelheart': (c, s, ink, r, d) {
    final k = _k(s);
    const rows = ['01100110', '11111111', '11111111', '01111110', '00111100', '00011000'];
    final b = 3.2 * k;
    final o = Offset(s.width - 34 * k, 16 * k);
    for (var y = 0; y < rows.length; y++) {
      for (var x = 0; x < 8; x++) {
        if (rows[y][x] == '1') c.drawRect(Rect.fromLTWH(o.dx + x * b, o.dy + y * b, b, b), _fill(ink, 0.8));
      }
    }
  },
  'pixelclouds': (c, s, ink, r, d) {
    final k = _k(s);
    final b = 6 * k;
    for (final (ox, oy) in [(s.width - 60 * k, s.height - 30 * k), (s.width * 0.3, s.height - 22 * k)]) {
      for (final (x, y, w) in const [(1, 0, 3), (0, 1, 6), (0, 2, 7)]) {
        c.drawRect(Rect.fromLTWH(ox + x * b, oy + y * b, w * b, b), _fill(ink, 0.8));
      }
    }
  },
  'snow': (c, s, ink, r, d) {
    final k = _k(s);
    final p = _line(ink, 0.6, 0.8);
    for (var i = 0; i < (14 * d).round() + 5; i++) {
      final o = Offset(r.nextDouble() * s.width, r.nextDouble() * s.height);
      final rad = (1.5 + r.nextDouble() * 3) * k;
      for (var a = 0; a < 3; a++) {
        final v = Offset(math.cos(a * math.pi / 3), math.sin(a * math.pi / 3)) * rad;
        c.drawLine(o - v, o + v, p);
      }
    }
  },
  'petals': (c, s, ink, r, d) {
    final k = _k(s);
    for (var i = 0; i < 10; i++) {
      c.save();
      c.translate(s.width * (0.3 + r.nextDouble() * 0.68), s.height * (0.15 + r.nextDouble() * 0.8));
      c.rotate(r.nextDouble() * math.pi * 2);
      c.drawOval(Rect.fromCenter(center: Offset.zero, width: 8 * k, height: 5 * k), _fill(ink, 0.5 + r.nextDouble() * 0.3));
      c.restore();
    }
  },
  'pumpkin': (c, s, ink, r, d) {
    final k = _k(s);
    final o = Offset(s.width - 34 * k, s.height - 22 * k);
    for (final dx in const [-10.0, 10.0, 0.0]) {
      c.drawOval(Rect.fromCenter(center: o.translate(dx * k, 0), width: 22 * k, height: 26 * k), _fill(ink, 0.75));
    }
    c.drawRect(Rect.fromLTWH(o.dx - 2 * k, o.dy - 19 * k, 4 * k, 7 * k), _fill(const Color(0xFF4D7C0F), 0.85));
  },
  'bag': (c, s, ink, r, d) {
    final k = _k(s);
    final rect = Rect.fromLTWH(s.width - 52 * k, s.height - 48 * k, 34 * k, 38 * k);
    c.drawArc(Rect.fromLTWH(rect.left + 8 * k, rect.top - 10 * k, 18 * k, 20 * k), math.pi, math.pi, false, _line(ink, 0.7, 2.2 * k));
    c.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(4 * k)), _fill(ink, 0.7));
    _heart(c, rect.center, 5 * k, _fill(Colors.white, 0.75));
  },
  'mushrooms': (c, s, ink, r, d) {
    final k = _k(s);
    for (var i = 0; i < 3; i++) {
      final x = s.width - (22 + i * 26) * k;
      final h = (16 + i * 5) * k;
      final w = (22 - i * 3) * k;
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 3 * k, s.height - h, 6 * k, h), Radius.circular(3 * k)), _fill(const Color(0xFFF5F0E6), 0.95));
      c.drawArc(Rect.fromCenter(center: Offset(x, s.height - h + 2 * k), width: w, height: w * 0.9), math.pi, math.pi, true, _fill(ink, 0.85));
      c.drawCircle(Offset(x - w * 0.18, s.height - h - w * 0.18), 1.8 * k, _fill(Colors.white, 0.9));
      c.drawCircle(Offset(x + w * 0.16, s.height - h - w * 0.08), 1.4 * k, _fill(Colors.white, 0.9));
    }
  },
  'pencil': (c, s, ink, r, d) {
    final k = _k(s);
    c.save();
    c.translate(s.width - 22 * k, s.height - 16 * k);
    c.rotate(-0.7);
    c.drawRect(Rect.fromLTWH(-60 * k, -4 * k, 50 * k, 8 * k), _fill(ink, 0.6));
    final tip = Path()
      ..moveTo(-10 * k, -4 * k)
      ..lineTo(0, 0)
      ..lineTo(-10 * k, 4 * k)
      ..close();
    c.drawPath(tip, _fill(ink, 0.9));
    c.restore();
  },
};

/// Names of every motif (for tests).
Iterable<String> get noteArtMotifs => _motifs.keys;

// ─────────────────────────────── Widgets ───────────────────────────────

/// Paints a card's background (gradient, optional image, illustration)
/// behind [child]. Cheap to scroll: the illustration sits in its own
/// RepaintBoundary and never animates.
class NoteCardSurface extends StatelessWidget {
  const NoteCardSurface({super.key, required this.look, required this.radius, required this.child, this.imageBuilder, this.seed = 7, this.detail = 1, this.selected = false});
  final ResolvedLook look;
  final double radius;
  final Widget child;

  /// Builds a background image from a media id (kept out of this file so
  /// it has no media dependencies).
  final Widget Function(String id)? imageBuilder;
  final int seed;
  final double detail;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final l = look;
    final r = BorderRadius.circular(l.look.radius ?? radius);
    final outline = Theme.of(context).colorScheme.outlineVariant;
    final border = selected
        ? Border.all(color: l.accent, width: 2)
        : (l.border != null ? Border.all(color: l.border!, width: 1.2) : (l.plain ? Border.all(color: outline.withValues(alpha: 0.55)) : null));
    final image = l.image != null && imageBuilder != null;
    final hasArt = l.motifs.isNotEmpty || image;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        border: border,
        color: l.top == l.bottom ? l.top : null,
        gradient: l.top == l.bottom ? null : LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [l.top, l.bottom]),
      ),
      child: hasArt
          ? ClipRRect(
              borderRadius: r,
              child: Stack(children: [
                Positioned.fill(
                  child: RepaintBoundary(
                    child: Stack(fit: StackFit.expand, children: [
                      if (image)
                        Opacity(
                          opacity: l.look.imageOpacity,
                          child: Transform.scale(scale: l.look.imageScale, alignment: Alignment(l.look.imageX, l.look.imageY), child: imageBuilder!(l.image!)),
                        ),
                      if (image)
                        // Keeps text readable over photos.
                        DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [l.top.withValues(alpha: 0.6), l.bottom.withValues(alpha: 0.25)]))),
                      if (l.motifs.isNotEmpty) CustomPaint(painter: NoteArtPainter(motifs: l.motifs, ink: l.ink, seed: seed, detail: detail)),
                    ]),
                  ),
                ),
                child,
              ]),
            )
          : child,
    );
  }
}

/// A small swatch of a preset, for pickers.
class NoteArtSwatch extends StatelessWidget {
  const NoteArtSwatch({super.key, required this.preset, this.adaptive = false, this.size = const Size(96, 72)});
  final NoteArtPreset preset;
  final bool adaptive;
  final Size size;

  @override
  Widget build(BuildContext context) {
    final look = ResolvedLook.of(Theme.of(context), CardLook(preset: preset.id, adaptive: adaptive));
    return SizedBox.fromSize(size: size, child: NoteCardSurface(look: look, radius: 12, seed: preset.id.hashCode, child: const SizedBox.expand()));
  }
}
