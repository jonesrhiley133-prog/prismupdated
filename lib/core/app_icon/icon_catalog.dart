import 'package:flutter/foundation.dart';

import 'package:prism_plurality/core/app_icon/icon_art.dart';
import 'package:prism_plurality/core/app_icon/icon_scenes.dart';
import 'package:prism_plurality/features/seasonal/seasonal_catalog.dart';
import 'package:prism_plurality/features/seasonal/seasonal_models.dart';

/// A named icon design.
@immutable
class IconDesign {
  const IconDesign(this.id, this.en, this.es, this.group, this.art);
  final String id, en, es, group;
  final IconArt art;
}

/// Groups for the 60 permanent designs.
const iconArtGroups = <(String, String, String)>[
  ('essentials', 'Essentials', 'Esenciales'),
  ('celestial', 'Celestial', 'Celestial'),
  ('tech', 'Technology & retro', 'Tecnología y retro'),
  ('nature', 'Cozy & nature', 'Acogedor y naturaleza'),
  ('artistic', 'Artistic', 'Artístico'),
  ('cute', 'Cute & playful', 'Tierno y divertido'),
];

// id|English|Spanish|group|bg|fg|logo|deco|c1|c2|c3
const _rows = '''
original|Original|Original|essentials|radial|prism|color|none|3B2A6E|120B26|C9B6FF
monoBlack|Monochrome Black|Monocromo negro|essentials|solid|prism|white|none|0E0E10|0E0E10|FFFFFF
monoWhite|Monochrome White|Monocromo blanco|essentials|solid|prism|black|none|F6F6F4|F6F6F4|111111
outline|Outline|Contorno|essentials|linear|prism|outline|none|141826|1E2440|9FD4FF
softMinimal|Soft Minimal|Suave minimalista|essentials|linear|prism|tint|none|F3E9E2|E7DCF2|8E7CC3
glass|Glass|Cristal|essentials|glass|prism|glass|none|5B8DEF|9B6BF2|FFFFFF
frosted|Frosted Glass|Cristal esmerilado|essentials|frosted|prism|glass|sparkles|BFD8F2|E6D8F7|FFFFFF
matte|Matte|Mate|essentials|matte|prism|tint|none|3C4A3E|3C4A3E|E9E2C8
chrome|Chrome|Cromo|essentials|chrome|prism|black|none|8A8F99|C9CED6|4A4F59
iridescent|Iridescent|Iridiscente|essentials|iridescent|prism|white|sparkles|FFB8E1|A8E6FF|C7B8FF
galactic|Galactic|Galáctico|celestial|nebula|prism|color|stars|0B0F2E|231651|FF6FD8
nebula2|Nebula|Nebulosa|celestial|nebula|crystal|none|stars|140A2E|3A1C71|4CC9F0
lunar2|Lunar|Lunar|celestial|starfield|moon|white|stars|0A1230|1B2A5A|F4F1DE
solar|Solar|Solar|celestial|radial|sun|white|none|FFB627|E85D04|FFE066
constellation2|Constellation|Constelación|celestial|starfield|constellation|none|none|0D1B3E|1E2F5E|FFFFFF
saturn|Saturn|Saturno|celestial|linear|planet|none|stars|2A1A4A|0B0716|F2C57C
stardust|Stardust|Polvo de estrellas|celestial|bokeh|star|white|sparkles|1D1240|5B2A86|FFD6F5
cosmicCrystal|Cosmic Crystal|Cristal cósmico|celestial|starfield|crystal|none|sparkles|120A2A|2E1A5C|9AE6FF
midnight|Midnight|Medianoche|celestial|linear|moon|white|stars|050814|141B3A|C8D1FF
aurora2|Aurora|Aurora|celestial|aurora|prism|white|stars|071A2B|3DFFB2|B37BFF
cyberpunk|Cyberpunk|Ciberpunk|tech|neon|prism|tint|none|0A0A14|FF2E93|00F0FF
holographic|Holographic|Holográfico|tech|iridescent|crystal|none|sparkles|9CF6F6|F7B2E6|C8B8FF
pixel|Pixel|Píxel|tech|pixel|prism|pixel|none|1B1B2F|3D3D6B|FF4F79
frutigerAero|Frutiger Aero|Frutiger Aero|tech|glass|drop|none|sparkles|48C6EF|7ED957|FFFFFF
y2k|Y2K|Y2K|tech|iridescent|star|black|sparkles|E2E2F0|B6A4FF|7FDBFF
circuit|Circuit|Circuito|tech|circuit|prism|tint|none|0B1F1A|21C08B|7CFFCB
neon|Neon|Neón|tech|neon|bolt|none|none|0B0B1A|B6FF3B|FF2E93
retroComputer|Retro Computer|Computadora retro|tech|scanlines|prism|tint|none|1A2B1A|0E1A0E|7CFF6B
digitalGlass|Digital Glass|Cristal digital|tech|grid|prism|glass|none|1B0B3A|3A1C71|FF6FD8
futuristic|Futuristic|Futurista|tech|chrome|crystal|none|rings|2B3240|9AA5B8|5CE1E6
cottagecore|Cottagecore|Cottagecore|nature|paper|flower|none|dots|F7EFE0|8BAE66|E8A0A9
botanical|Botanical|Botánico|nature|leaves|leaf|none|none|E5EFD9|9CC08A|3E7B48
mushroom|Mushroom|Hongo|nature|mushrooms|mushroom|none|none|7A9E3E|4F6B2A|D7263D
forest|Forest|Bosque|nature|forest|prism|white|stars|1F3B2A|0E2016|2E6B3E
ocean|Ocean|Océano|nature|waves|drop|none|none|0B6E99|073B4C|5FC8E8
cloud|Cloud|Nube|nature|clouds|cloud|color|none|8EC9F2|D6EEFF|FFFFFF
knitted|Knitted|Tejido|nature|knit|heart|none|none|C96F5B|E9D3B8|F2E3C6
wooden|Wooden|Madera|nature|wood|prism|white|none|8B5A2B|5C3A1A|F2D3A0
floral|Floral|Floral|nature|dots|flower|none|sparkles|FFF1F4|F7B7CE|E26D8C
rainyWindow|Rainy Window|Ventana lluviosa|nature|rain|prism|glass|none|3F5E78|1F3347|BFD8EA
watercolor|Watercolor|Acuarela|artistic|watercolor|prism|tint|none|FFF8F0|8EC5E8|E58FA6
sketchbook|Sketchbook|Cuaderno de bocetos|artistic|sketch|pencil|black|none|F8F5EE|6B6B6B|E8B04A
scrapbook|Scrapbook|Álbum|artistic|paper|heart|none|dots|FDF6EC|D9725E|7EA8BE
gothic|Gothic|Gótico|artistic|stained|arch|white|none|4B1D3F|8E1B2E|2E2A5C
grunge|Grunge|Grunge|artistic|grunge|prism|white|none|2B2A28|6B705C|A5494C
punk|Punk|Punk|artistic|plaid|bolt|none|none|B3001B|111111|FFBE0B
artDeco|Art Deco|Art Déco|artistic|deco|fan|white|none|0D0D0D|D4AF37|F5F0E6
victorian|Victorian|Victoriano|artistic|damask|prism|tint|none|5E2129|C9A227|F1E6D6
stainedGlass|Stained Glass|Vitral|artistic|stained|prism|white|none|1F6FB2|E3A42B|7B2D8B
paperCutout|Paper Cutout|Papel recortado|artistic|cutout|prism|white|none|FFE8D6|F4A261|E76F51
kawaii|Kawaii|Kawaii|cute|dots|heart|white|sparkles|FFE3EE|FF7AB6|FF5C8A
pastel|Pastel|Pastel|cute|watercolor|prism|tint|none|FDF7FF|BDE0FE|9B7FD1
plush|Plush|Peluche|cute|knit|prism|white|none|D9A5B3|F6E3E8|C27C8E
candy|Candy|Dulce|cute|stripes|candy|none|none|FFF7FB|FF4F9A|5CE1E6
ribbon|Ribbon|Lazo|cute|linear|bow|none|sparkles|FFE0EC|FFC2D9|E8355E
notebook|Notebook|Cuaderno|cute|notebook|pencil|tint|none|FFFFFF|4A6FA5|E26D5C
music|Music|Música|cute|staff|note|none|none|1D3557|457B9D|F1C453
arcade|Arcade|Arcade|cute|checker|gamepad|none|stars|0D0221|2E1A5C|FF2A6D
dreamcore|Dreamcore|Dreamcore|cute|clouds|prism|tint|sparkles|F9D5E5|A7C7E7|8E6BB0
fairycore|Fairycore|Fairycore|cute|bokeh|flower|none|sparkles|2A2340|6E8B5E|F6C1D6
''';

int _hex(String h) => 0xFF000000 | int.parse(h, radix: 16);

/// The figure each older design used, now a decoration on the Prism.
const _figureTrims = <String, List<String>>{
  'planet': ['ring', 'ringFront'],
  'moon': ['moon'],
  'sun': ['sun'],
  'star': ['star'],
  'constellation': ['constellation'],
  'crystal': ['crystals'],
  'mushroom': ['mushrooms'],
  'leaf': ['leavesGreen'],
  'cloud': ['clouds'],
  'drop': ['drops'],
  'flower': ['flowers'],
  'heart': ['heart'],
  'bow': ['bow'],
  'note': ['notes'],
  'gamepad': ['pixels'],
  'candy': ['candy'],
  'arch': ['arch'],
  'fan': ['fan'],
  'bolt': ['bolt'],
  'pencil': ['sketch'],
};

/// Extra theme decorations for particular designs.
const _extraTrims = <String, List<String>>{
  'galactic': ['orbit', 'orbitFront'],
  'forest': ['leavesGreen'],
  'ocean': ['waterline'],
  'rainyWindow': ['drops'],
  'knitted': ['scarf'],
  'victorian': ['goldEdges'],
  'stainedGlass': ['goldEdges'],
  'artDeco': ['goldEdges'],
  'plush': ['bow'],
  'dreamcore': ['clouds'],
  'botanical': ['vines'],
  'kawaii': ['hearts'],
  'pixel': ['pixels'],
  'futuristic': ['ring', 'ringFront'],
  'cottagecore': ['flowerCrown'],
};

const _glowGroups = {'celestial', 'tech'};

List<IconDesign>? _permanent;

/// The 60 permanent designs. Each keeps the Prism in the middle, on a
/// backdrop drawn for its theme, with decorations on the Prism itself.
List<IconDesign> get permanentIconDesigns => _permanent ??= [
  for (final l in _rows.split('\n'))
    if (l.trim().isNotEmpty)
      () {
        final p = l.split('|');
        final logo = p[6] == 'none' ? 'color' : p[6];
        return IconDesign(
          p[0],
          p[1],
          p[2],
          p[3],
          IconArt(
            bg: p[4],
            fg: 'prism',
            logo: logo,
            deco: p[7],
            c1: _hex(p[8]),
            c2: _hex(p[9]),
            c3: _hex(p[10]),
            trims: [...?_figureTrims[p[5]], ...?_extraTrims[p[0]]],
            glow: _glowGroups.contains(p[3]) ? _hex(p[10]) : null,
          ),
        );
      }(),
];

// id|English|Spanish|bg|logo|deco|c1|c2|c3|glow|trims
const _pluralRows = '''
manyFacets|Many Facets|Muchas facetas|nebula|color|sparkles|1A0B3A|3A1C71|FF8FB1|FFB39DFF|refraction,lightBands
innerWorld|Inner World|Mundo interior|forest|color|stars|14281E|0A1A12|FFE9A8|FFFFE9A8|doorway,leavesGreen
systemWeb|System Web|Red del sistema|starfield|color|none|0D1B3E|1E2F5E|FFFFFF|FF9AE6FF|threads
frontRoom|Front Room|Sala del frente|radial|color|sparkles|5A2A14|1A0A05|FFE9A8|FFFFC94D|halo,lightsWarm
companions|Companions|Compañía|aurora|color|stars|071A2B|3DFFB2|B37BFF|FFB37BFF|companions
mirrorHall|Hall of Mirrors|Sala de espejos|grid|color|none|1B0B3A|3A1C71|FF6FD8|FFFF6FD8|mirrors
kaleidoscope|Kaleidoscope|Caleidoscopio|iridescent|color|sparkles|FFB8E1|A8E6FF|C7B8FF||kaleido
patchwork|Patchwork|Retazos|knit|color|none|8E6BB0|E9D3F0|F2E3C6||patchwork
nesting|Nesting|Anidados|radial|color|rings|2E1A5C|120A2A|C9B6FF|FFC9B6FF|nested
orbiting|Orbiting|En órbita|starfield|color|stars|0A0E2E|231651|FFD6F5|FFFFD6F5|orbit,orbitFront
flock|Flock|Bandada|clouds|tint|none|F9D5E5|A7C7E7|6E5A9A||birds
sharedJournal|Shared Journal|Diario compartido|paper|tint|dots|FDF6EC|E8D8C0|8E7CC3||pages
innerGarden|Inner Garden|Jardín interior|watercolor|color|none|FFF8F0|B5E3C8|E58FA6||garden
switching|Switching|Cambio|linear|color|stars|FFB627|2A1B5E|FFFFFF|FFFFE9A8|dayNight
mist|Mist|Niebla|bokeh|color|sparkles|5A6E8C|2A2A4A|F0EAFF|FFF0EAFF|fog
grounding|Grounding|Anclaje|waves|color|none|0B6E99|073B4C|5FC8E8|FF5FC8E8|anchor
bridges|Bridges|Puentes|aurora|color|stars|0A1A2E|7CFFCB|FFB8E1|FFFFE9C2|bridge,bubbles
keyring|Keyring|Llavero|damask|color|none|3A1E4A|C9A227|F1E6D6|FFE8C55A|keys
tapestry|Tapestry|Tapiz|stained|color|none|2E1A5C|C9A227|7B2D8B||tapestry
lighthouse|Lighthouse|Faro|waves|color|stars|0A1430|14385C|FFF1C1|FFFFF1C1|beam
''';

List<IconDesign>? _plural;

/// Twenty plurality designs: many facets, inner worlds, companions, threads.
List<IconDesign> get pluralIconDesigns => _plural ??= [
  for (final l in _pluralRows.split('\n'))
    if (l.trim().isNotEmpty)
      () {
        final p = l.split('|');
        return IconDesign(
          p[0],
          p[1],
          p[2],
          'plural',
          IconArt(
            bg: p[3],
            fg: 'prism',
            logo: p[4],
            deco: p[5],
            c1: _hex(p[6]),
            c2: _hex(p[7]),
            c3: _hex(p[8]),
            glow: p[9].isEmpty ? null : int.parse(p[9], radix: 16),
            trims: p[10].split(','),
          ),
        );
      }(),
];

List<IconDesign>? _flags;

/// One icon per pride flag (and plurality flag): the flag laid over the
/// Prism, in a drawn scene decorated with the flag's colours.
List<IconDesign> get prideFlagIconDesigns => _flags ??= [
  for (final (i, f) in prideFlags.indexed)
    IconDesign(
      'flag${f.id[0].toUpperCase()}${f.id.substring(1)}',
      f.en,
      f.es,
      'flags',
      IconArt(
        bg: 'linear',
        fg: 'prism',
        scene: 'flag.${f.id}',
        v: i,
        trims: [if (i % 5 == 2 || i % 5 == 4) 'flagBeam'],
        c1: f.stripes.first,
        c2: f.stripes.last,
        c3: f.stripes[f.stripes.length ~/ 2],
      ),
    ),
];

IconDesign? iconDesignById(String id) {
  for (final d in [...permanentIconDesigns, ...pluralIconDesigns, ...prideFlagIconDesigns]) {
    if (d.id == id) return d;
  }
  final m = RegExp(r'^seas[._]([a-z]+)[._](\d+)$').firstMatch(id);
  if (m != null) {
    final list = seasonalIconDesigns(m[1]!);
    final n = int.parse(m[2]!);
    if (n < list.length) return list[n];
  }
  return null;
}

/// How the Prism is lit in each scene: (glass tint, glow behind).
const _sceneLook = <String, (int?, int?)>{
  'christmas': (null, 0xFFFFD27A),
  'halloween': (0xFFFFE6CC, 0xFFFF8A1F),
  'harvest': (0xFFFFF0DC, 0xFFFFC067),
  'fireworks': (null, 0xFFFFD34D),
  'hearts': (0xFFFFE3EC, 0xFFFFFFFF),
  'meadow': (0xFFD9D0F5, null),
  'lanterns': (0xFFFFEEDD, 0xFFFFB627),
  'diyas': (0xFFFFF0D8, 0xFFFFB627),
  'powder': (0xFFD8CCF5, null),
  'crescent': (0xFFF4FFF8, 0xFFE8C55A),
  'eidfitr': (0xFFFFF6EC, 0xFFFFD36B),
  'midautumn': (0xFFFFF8E6, 0xFFFFE9A8),
  'seollal': (0xFFF4F8FF, null),
  'eidadha': (0xFFFFF4E4, 0xFFFFE0A0),
  'candles': (0xFFEAF2FF, 0xFF9AD0FF),
  'kinara': (0xFFFFF4E0, 0xFFFFB627),
  'muertos': (0xFFFFF0F4, 0xFFFF9F1C),
  'carnival': (0xFFF6E8FF, 0xFFFFD34D),
  'clover': (0xFFEFFFF2, 0xFFB6FF9B),
  'pride': (null, 0xFFFFFFFF),
  'koinobori': (0xFFC8DCF5, null),
  'earth': (0xFFEFFFF6, 0xFF7EC8F0),
  'blossom': (0xFFF0C8DC, null),
  'beach': (0xFFFFF6E8, 0xFFFFD34D),
  'snowpeaks': (0xFFE3EEFF, 0xFFBFE3FF),
  'rain': (0xFFE8F2FF, null),
};

/// Five icons per holiday or season: (scene, variant, decorations).
const _seasonalTable = <String, List<(String, int, String)>>{
  'christmas': [('christmas', 0, 'snowcap,lights,star'), ('christmas', 1, 'gift'), ('christmas', 2, 'garland,baubles,star'), ('christmas', 3, 'snowcap,icicles,starSilver'), ('christmas', 4, 'lights,baubles')],
  'halloween': [('halloween', 0, 'witchHat'), ('halloween', 1, 'pumpkin'), ('halloween', 2, 'drips,spider'), ('halloween', 3, 'cobweb,spider'), ('halloween', 4, 'dripsPurple,witchHat')],
  'thanksgiving': [('harvest', 0, 'leaves'), ('harvest', 1, 'scarf,leaves'), ('harvest', 2, 'lightsWarm'), ('harvest', 3, 'scarf'), ('harvest', 4, 'leaves,lightsWarm')],
  'nye': [('fireworks', 0, 'partyHat,confetti'), ('fireworks', 1, 'goldEdges,confetti'), ('fireworks', 2, 'streamers'), ('fireworks', 3, 'partyHatPink,streamers'), ('fireworks', 4, 'star,goldEdges')],
  'newyear': [('fireworks', 3, 'confetti'), ('fireworks', 2, 'partyHat'), ('fireworks', 4, 'goldEdges,lightsWarm'), ('fireworks', 0, 'starSilver,confetti'), ('fireworks', 1, 'partyHatPink')],
  'valentine': [('hearts', 0, 'heart'), ('hearts', 1, 'hearts,bow'), ('hearts', 2, 'flowerCrown,hearts'), ('hearts', 3, 'heartGold,lightsWarm'), ('hearts', 4, 'gift')],
  'easter': [('meadow', 0, 'bunny'), ('meadow', 1, 'eggStripes'), ('meadow', 2, 'flowers'), ('meadow', 3, 'bunny,flowers'), ('meadow', 4, 'eggStripes,flowerCrown')],
  'lunarnewyear': [('lanterns', 0, 'tassel,coins'), ('lanterns', 1, 'goldEdges,lantern'), ('lanterns', 3, 'tassel,coins'), ('lanterns', 2, 'goldEdges,lightsWarm'), ('lanterns', 4, 'lantern,coins')],
  'midautumn': [('midautumn', 0, 'mooncakes'), ('midautumn', 1, 'lantern,mooncakes'), ('midautumn', 2, 'goldEdges'), ('midautumn', 3, 'mooncakes,lightsWarm'), ('midautumn', 4, 'lantern')],
  'chuseok': [('harvest', 0, 'saekdong'), ('harvest', 1, 'pouch'), ('harvest', 3, 'saekdong,goldEdges'), ('harvest', 4, 'pouch,leaves'), ('harvest', 2, 'scarfBlue')],
  'seollal': [('seollal', 0, 'saekdong'), ('seollal', 1, 'pouch'), ('seollal', 2, 'saekdong,pouch'), ('seollal', 3, 'scarfBlue'), ('seollal', 4, 'saekdong')],
  'diwali': [('diyas', 0, 'flame,marigolds'), ('diyas', 1, 'lightsWarm,marigolds'), ('diyas', 2, 'flame,goldEdges'), ('diyas', 3, 'marigoldCrown'), ('diyas', 4, 'lightsWarm,flame')],
  'holi': [('powder', 0, 'splash'), ('powder', 1, 'splash,confetti'), ('powder', 2, 'splash,flowerCrown'), ('powder', 3, 'splash,streamers'), ('powder', 4, 'splash')],
  'ramadan': [('crescent', 0, 'crescent,fanous'), ('crescent', 1, 'crescent'), ('crescent', 2, 'fanous,starPattern'), ('crescent', 3, 'starPattern,goldEdges'), ('crescent', 4, 'crescent,lightsWarm')],
  'eidfitr': [('eidfitr', 0, 'giftGold'), ('eidfitr', 1, 'confetti'), ('eidfitr', 2, 'lightsWarm'), ('eidfitr', 3, 'starPattern,goldEdges'), ('eidfitr', 4, 'gift')],
  'eidadha': [('eidadha', 0, 'flock,goldEdges'), ('eidadha', 1, 'crescent,flock'), ('eidadha', 2, 'flock,starPattern'), ('eidadha', 3, 'flock,lightsWarm'), ('eidadha', 4, 'goldEdges')],
  'hanukkah': [('candles', 0, 'menorah,starSilver'), ('candles', 1, 'flameBlue'), ('candles', 2, 'menorah'), ('candles', 3, 'starSilver,lightsWarm'), ('candles', 4, 'menorah,goldEdges')],
  'kwanzaa': [('kinara', 0, 'kinara'), ('kinara', 1, 'woven'), ('kinara', 2, 'kinara,woven'), ('kinara', 3, 'flame,woven'), ('kinara', 4, 'kinara,goldEdges')],
  'diademuertos': [('muertos', 0, 'marigoldCrown,papel'), ('muertos', 1, 'skull'), ('muertos', 2, 'marigolds,skull'), ('muertos', 3, 'papel'), ('muertos', 4, 'skull,marigoldCrown')],
  'mardigras': [('carnival', 0, 'beads,mask'), ('carnival', 1, 'beads'), ('carnival', 2, 'maskGold'), ('carnival', 3, 'mask,confetti'), ('carnival', 4, 'beads,goldEdges')],
  'carnival': [('carnival', 2, 'maskGold,confetti'), ('carnival', 4, 'streamers,beads'), ('carnival', 1, 'mask'), ('carnival', 0, 'confetti,partyHat'), ('carnival', 3, 'beads,streamers')],
  'stpatricks': [('clover', 0, 'topHat'), ('clover', 1, 'clovers'), ('clover', 2, 'coins,rainbowEdges'), ('clover', 3, 'topHat,coins'), ('clover', 4, 'clovers,goldEdges')],
  'pride': [('flag.rainbow', 0, 'flagBeam'), ('flag.progress', 1, ''), ('flag.trans', 3, ''), ('flag.intersexProgress', 4, 'flagBeam'), ('flag.nonbinary', 2, '')],
  'childrensday': [('koinobori', 0, 'kite'), ('koinobori', 1, 'partyHat'), ('koinobori', 2, 'kite,confetti'), ('koinobori', 3, 'flowerCrown'), ('koinobori', 4, 'streamers')],
  'earthday': [('earth', 0, 'vines'), ('earth', 1, 'vines,flowers'), ('earth', 2, 'leavesGreen'), ('earth', 3, 'vines'), ('earth', 4, 'flowers,leavesGreen')],
  'cherryblossom': [('blossom', 0, 'blossoms'), ('blossom', 1, 'blossoms,flowerCrown'), ('blossom', 2, 'blossoms,lantern'), ('blossom', 3, 'blossoms,bow'), ('blossom', 4, 'blossoms')],
  'spring': [('meadow', 3, 'flowers'), ('meadow', 1, 'vines'), ('meadow', 4, 'flowerCrown,birds'), ('meadow', 0, 'umbrella,drops'), ('meadow', 2, 'blossoms')],
  'summer': [('beach', 0, 'sunglasses'), ('beach', 1, 'lei'), ('beach', 2, 'shells,waterline'), ('beach', 3, 'sunglasses,lei'), ('beach', 4, 'lightsWarm,shells')],
  'autumn': [('harvest', 1, 'leaves'), ('harvest', 2, 'scarf'), ('harvest', 3, 'leaves,scarf'), ('harvest', 0, 'lightsWarm,leaves'), ('harvest', 4, 'scarf')],
  'winter': [('snowpeaks', 0, 'snowcap'), ('snowpeaks', 1, 'snowcap,icicles'), ('snowpeaks', 2, 'scarfBlue,snowcap'), ('snowpeaks', 3, 'icicles,starSilver'), ('snowpeaks', 4, 'scarfBlue')],
  'rainy': [('rain', 0, 'umbrella,drops'), ('rain', 1, 'drops'), ('rain', 2, 'umbrellaBlue'), ('rain', 3, 'drops,leavesGreen'), ('rain', 4, 'umbrellaBlue,drops')],
  'monsoon': [('rain', 2, 'drops,waterline'), ('rain', 3, 'umbrella'), ('rain', 0, 'waterline'), ('rain', 1, 'umbrellaBlue,waterline'), ('rain', 4, 'drops,birdsLight')],
};

/// Every holiday and season that has icons.
Iterable<String> get seasonalIconCollections => _seasonalTable.keys;

final Map<String, List<IconDesign>> _seasonal = {};

/// Five icons for a holiday or season. Each is the Prism in a scene drawn
/// for the occasion, decorated for it (a snow cap and lights at Christmas,
/// a witch's hat at Halloween, lanterns at Lunar New Year...). All of them
/// are real launcher icons on Android.
List<IconDesign> seasonalIconDesigns(String collectionId) =>
    _seasonal.putIfAbsent(collectionId, () {
      final rows = _seasonalTable[collectionId];
      final col = collectionById(collectionId);
      if (rows == null || col == null || col.kind == SeasonalKind.living) {
        return const [];
      }
      final pal = col.variations.first.palette;
      return [
        for (final (i, (scene, v, trims)) in rows.indexed)
          IconDesign(
            'seas_${collectionId}_$i',
            '${col.name} ${i + 1}',
            '${col.name} ${i + 1}',
            collectionId,
            IconArt(
              bg: 'linear',
              fg: 'prism',
              scene: scene,
              v: v,
              trims: [for (final t in trims.split(',')) if (t.isNotEmpty) t],
              tint: _sceneLook[scene]?.$1,
              glow: _sceneLook[scene]?.$2,
              c1: pal.primary,
              c2: pal.base,
              c3: pal.accent,
            ),
          ),
      ];
    });

/// Every seasonal icon, in catalogue order.
List<IconDesign> get allSeasonalIconDesigns => [
  for (final c in seasonalIconCollections) ...seasonalIconDesigns(c),
];
