import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:prism_plurality/features/scrapbook/scrap_texture_painter.dart';
import 'package:prism_plurality/features/scrapbook/scrap_textures.dart';
import 'package:prism_plurality/shared/fonts/prism_fonts.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

// ── Catalogs ─────────────────────────────────────────────────────────────────

enum PaperRule { none, lined, grid, dotted }

/// One letter paper: colours, an optional procedural texture and ruling.
class LetterPaper {
  const LetterPaper(
    this.id,
    this.en,
    this.es,
    this.bg,
    this.ink, {
    this.texture,
    this.textureOpacity = 0.35,
    this.rule = PaperRule.none,
    this.margin = false,
    this.deckle = false,
  });
  final String id, en, es;
  final Color bg, ink;
  final String? texture;
  final double textureOpacity;
  final PaperRule rule;

  /// A red margin line, like school paper.
  final bool margin;

  /// A soft torn-edge border.
  final bool deckle;
  String label(BuildContext c) => tr(c, en, es);
}

const letterPapers = <LetterPaper>[
  LetterPaper('plain', 'Plain', 'Liso', Color(0xFFFFFDF8), Color(0xFF3B3B58)),
  LetterPaper(
    'cream',
    'Cream laid',
    'Crema verjurada',
    Color(0xFFF6EEDB),
    Color(0xFF4A3B26),
    texture: 'paper-cream',
  ),
  LetterPaper(
    'aged',
    'Aged parchment',
    'Pergamino antiguo',
    Color(0xFFEBDDBD),
    Color(0xFF4A3420),
    texture: 'aged-sepia',
    textureOpacity: 0.55,
    deckle: true,
  ),
  LetterPaper(
    'lined',
    'Lined notebook',
    'Cuaderno rayado',
    Color(0xFFFFFFFF),
    Color(0xFF2B3A55),
    rule: PaperRule.lined,
    margin: true,
  ),
  LetterPaper(
    'legal',
    'Legal pad',
    'Bloc amarillo',
    Color(0xFFFFF7C2),
    Color(0xFF3A3420),
    rule: PaperRule.lined,
    margin: true,
  ),
  LetterPaper(
    'grid',
    'Graph paper',
    'Papel cuadriculado',
    Color(0xFFF7FBFF),
    Color(0xFF26364D),
    rule: PaperRule.grid,
  ),
  LetterPaper(
    'dots',
    'Dot grid',
    'Puntos',
    Color(0xFFFDFCF9),
    Color(0xFF333333),
    rule: PaperRule.dotted,
  ),
  LetterPaper(
    'floral',
    'Meadow flowers',
    'Flores silvestres',
    Color(0xFFFFF0F3),
    Color(0xFF6B3A4A),
    texture: 'fl-ditsy',
    textureOpacity: 0.22,
  ),
  LetterPaper(
    'vines',
    'Climbing vines',
    'Enredaderas',
    Color(0xFFF1F7EC),
    Color(0xFF2F4F35),
    texture: 'fl-vines',
    textureOpacity: 0.25,
  ),
  LetterPaper(
    'leaves',
    'Autumn leaves',
    'Hojas de otoño',
    Color(0xFFFFF3E3),
    Color(0xFF5A3418),
    texture: 'nt-leaves',
    textureOpacity: 0.22,
  ),
  LetterPaper(
    'snow',
    'Snowflakes',
    'Copos de nieve',
    Color(0xFFF1F6FC),
    Color(0xFF213B5C),
    texture: 'nt-snow',
    textureOpacity: 0.3,
  ),
  LetterPaper(
    'ocean',
    'Ocean waves',
    'Olas',
    Color(0xFFE6F3FA),
    Color(0xFF1D4560),
    texture: 'nt-waves',
    textureOpacity: 0.22,
  ),
  LetterPaper(
    'starry',
    'Starry night',
    'Noche estrellada',
    Color(0xFF1F2547),
    Color(0xFFEDE8FF),
    texture: 'sk-stars',
    textureOpacity: 0.6,
  ),
  LetterPaper(
    'moons',
    'Moons',
    'Lunas',
    Color(0xFF2A2440),
    Color(0xFFF3ECFF),
    texture: 'sk-moons',
    textureOpacity: 0.45,
  ),
  LetterPaper(
    'clouds',
    'Clouds',
    'Nubes',
    Color(0xFFEFF6FF),
    Color(0xFF2C4161),
    texture: 'sk-clouds',
    textureOpacity: 0.35,
  ),
  LetterPaper(
    'hearts',
    'Little hearts',
    'Corazones',
    Color(0xFFFFF0F5),
    Color(0xFF6E2C4A),
    texture: 'rp-hearts',
    textureOpacity: 0.18,
  ),
  LetterPaper(
    'sunny',
    'Sunny day',
    'Día soleado',
    Color(0xFFFFF6D9),
    Color(0xFF5A4414),
  ),
  LetterPaper(
    'linen',
    'Linen',
    'Lino',
    Color(0xFFF2EDE4),
    Color(0xFF3E3A33),
    texture: 'cl-linen',
    textureOpacity: 0.5,
  ),
  LetterPaper(
    'kraft',
    'Kraft',
    'Kraft',
    Color(0xFFD7B98E),
    Color(0xFF3B2A16),
    texture: 'm-kraft',
    textureOpacity: 0.6,
  ),
  LetterPaper(
    'gingham',
    'Picnic gingham',
    'Vichy',
    Color(0xFFFFFFFF),
    Color(0xFF3A2C2C),
    texture: 'wv-gingham',
    textureOpacity: 0.12,
  ),
  LetterPaper(
    'marble',
    'Marble',
    'Mármol',
    Color(0xFFF7F7F7),
    Color(0xFF2E2E2E),
    texture: 'st-marble',
    textureOpacity: 0.45,
  ),
  LetterPaper(
    'midnight',
    'Midnight ink',
    'Tinta nocturna',
    Color(0xFF14161F),
    Color(0xFFE8E6F0),
  ),
];

/// Cozy's original stationery keys map onto papers, so old letters keep
/// their look.
const _legacyPaper = {
  'plain': 'plain',
  'floral': 'floral',
  'starry': 'starry',
  'leafy': 'vines',
  'sunny': 'sunny',
  'ocean': 'ocean',
  'postcard': 'kraft',
};

LetterPaper paperById(String? id) =>
    letterPapers.where((p) => p.id == (_legacyPaper[id] ?? id)).firstOrNull ??
    letterPapers.first;

/// Stamps: an emoji on a perforated tile.
const letterStamps = <(String, String, Color)>[
  ('none', '', Color(0x00000000)),
  ('heart', '💌', Color(0xFFF8C8D4)),
  ('rose', '🌹', Color(0xFFF4B6B6)),
  ('blossom', '🌸', Color(0xFFFFD6E5)),
  ('sunflower', '🌻', Color(0xFFFFE08A)),
  ('leaf', '🍃', Color(0xFFC8E6C9)),
  ('maple', '🍁', Color(0xFFFFCC99)),
  ('mushroom', '🍄', Color(0xFFF7C8B5)),
  ('star', '⭐', Color(0xFFFFF0A8)),
  ('moon', '🌙', Color(0xFFCFC8F2)),
  ('sun', '☀️', Color(0xFFFFE6A3)),
  ('rainbow', '🌈', Color(0xFFD6E9FF)),
  ('cloud', '☁️', Color(0xFFDCEBFA)),
  ('snow', '❄️', Color(0xFFD9ECFF)),
  ('wave', '🌊', Color(0xFFBFE3F2)),
  ('shell', '🐚', Color(0xFFF6DCC8)),
  ('cat', '🐈', Color(0xFFF2E1C9)),
  ('dog', '🐕', Color(0xFFEBD9C3)),
  ('bunny', '🐇', Color(0xFFF1E4F3)),
  ('bear', '🧸', Color(0xFFE9D3B4)),
  ('bee', '🐝', Color(0xFFFFE9A6)),
  ('butterfly', '🦋', Color(0xFFCFE3FF)),
  ('frog', '🐸', Color(0xFFCDEBC1)),
  ('tea', '🍵', Color(0xFFD9EBC9)),
  ('cake', '🎂', Color(0xFFFFD9E1)),
  ('gift', '🎁', Color(0xFFFFD1D1)),
  ('balloon', '🎈', Color(0xFFFFC9C9)),
  ('book', '📚', Color(0xFFE0D7F5)),
  ('music', '🎵', Color(0xFFD6E4FF)),
  ('art', '🎨', Color(0xFFFFE2C2)),
  ('house', '🏡', Color(0xFFDDEFD3)),
  ('candle', '🕯️', Color(0xFFFFEBC2)),
  ('pumpkin', '🎃', Color(0xFFFFD2A1)),
  ('tree', '🎄', Color(0xFFC9E8CF)),
  ('prism', '🔮', Color(0xFFE3D5FF)),
];

(String, String, Color)? stampById(String? id) =>
    letterStamps.where((s) => s.$1 == id && s.$1 != 'none').firstOrNull;

const letterEnvelopes = <(String, String, String, Color)>[
  ('cream', 'Cream', 'Crema', Color(0xFFF5EBD7)),
  ('white', 'White', 'Blanco', Color(0xFFFBFBFB)),
  ('kraft', 'Kraft', 'Kraft', Color(0xFFC9A57A)),
  ('blush', 'Blush', 'Rosa', Color(0xFFF6D3DB)),
  ('sage', 'Sage', 'Salvia', Color(0xFFCFE0C8)),
  ('sky', 'Sky', 'Cielo', Color(0xFFCFE3F5)),
  ('lavender', 'Lavender', 'Lavanda', Color(0xFFDCD2F2)),
  ('butter', 'Butter', 'Mantequilla', Color(0xFFFFF0B8)),
  ('peach', 'Peach', 'Melocotón', Color(0xFFFFD9BF)),
  ('navy', 'Navy', 'Marino', Color(0xFF26355C)),
  ('forest', 'Forest', 'Bosque', Color(0xFF2F4F3A)),
  ('wine', 'Wine', 'Vino', Color(0xFF6B2737)),
];

Color envelopeColor(String? id) =>
    letterEnvelopes.where((e) => e.$1 == id).firstOrNull?.$4 ??
    letterEnvelopes.first.$4;

/// A starting point for a letter: design plus opening text.
class LetterTemplate {
  const LetterTemplate(
    this.id,
    this.category,
    this.en,
    this.es, {
    required this.paper,
    this.font,
    this.stamp = 'heart',
    this.envelope = 'cream',
    this.subjectEn = '',
    this.subjectEs = '',
    this.bodyEn = '',
    this.bodyEs = '',
  });
  final String id, category, en, es, paper, stamp, envelope;
  final String? font;
  final String subjectEn, subjectEs, bodyEn, bodyEs;
  String label(BuildContext c) => tr(c, en, es);
}

const letterTemplateCategories = <String, (String, String)>{
  'everyday': ('Everyday', 'Cotidianas'),
  'care': ('Care & comfort', 'Cuidado y consuelo'),
  'celebrate': ('Celebrations', 'Celebraciones'),
  'system': ('Within the system', 'Dentro del sistema'),
  'seasons': ('Seasons', 'Estaciones'),
};

const letterTemplates = <LetterTemplate>[
  LetterTemplate(
    'blank',
    'everyday',
    'Blank letter',
    'Carta en blanco',
    paper: 'plain',
    stamp: 'none',
  ),
  LetterTemplate(
    'note',
    'everyday',
    'Quick note',
    'Nota rápida',
    paper: 'legal',
    font: 'g:Patrick Hand',
    stamp: 'star',
    subjectEn: 'A quick note',
    subjectEs: 'Una nota rápida',
  ),
  LetterTemplate(
    'checkin',
    'everyday',
    'Checking in',
    'Para saber de ti',
    paper: 'lined',
    font: 'g:Kalam',
    stamp: 'tea',
    envelope: 'sage',
    subjectEn: 'Just checking in',
    subjectEs: 'Solo quería saber de ti',
    bodyEn:
        'How have things been lately? I was thinking about you and wanted to ask how you’re doing.',
    bodyEs:
        '¿Qué tal te va últimamente? Pensaba en ti y quería preguntarte cómo estás.',
  ),
  LetterTemplate(
    'thanks',
    'everyday',
    'Thank you',
    'Gracias',
    paper: 'cream',
    font: 'g:Caveat',
    stamp: 'sunflower',
    envelope: 'butter',
    subjectEn: 'Thank you',
    subjectEs: 'Gracias',
    bodyEn: 'I wanted to say thank you for ',
    bodyEs: 'Quería darte las gracias por ',
  ),
  LetterTemplate(
    'sorry',
    'everyday',
    'Apology',
    'Disculpa',
    paper: 'clouds',
    font: 'g:Kalam',
    stamp: 'cloud',
    envelope: 'sky',
    subjectEn: 'I’m sorry',
    subjectEs: 'Lo siento',
    bodyEn: 'I’ve been thinking about what happened, and I’m sorry for ',
    bodyEs: 'He estado pensando en lo que pasó y siento ',
  ),
  LetterTemplate(
    'postcard',
    'everyday',
    'Postcard',
    'Postal',
    paper: 'kraft',
    font: 'g:Gochi Hand',
    stamp: 'house',
    envelope: 'kraft',
    subjectEn: 'Greetings from…',
    subjectEs: 'Saludos desde…',
  ),
  LetterTemplate(
    'comfort',
    'care',
    'Rough day',
    'Día difícil',
    paper: 'linen',
    font: 'g:Indie Flower',
    stamp: 'bear',
    envelope: 'lavender',
    subjectEn: 'For a rough day',
    subjectEs: 'Para un día difícil',
    bodyEn:
        'If today is heavy, that’s okay. You don’t have to carry it all at once. ',
    bodyEs: 'Si hoy pesa, está bien. No tienes que cargarlo todo de golpe. ',
  ),
  LetterTemplate(
    'proud',
    'care',
    'Proud of you',
    'Orgullo',
    paper: 'sunny',
    font: 'g:Caveat',
    stamp: 'star',
    envelope: 'butter',
    subjectEn: 'I’m proud of you',
    subjectEs: 'Estoy orgulloso/a de ti',
    bodyEn: 'I noticed how hard you worked on ',
    bodyEs: 'Me fijé en lo mucho que te esforzaste en ',
  ),
  LetterTemplate(
    'encourage',
    'care',
    'Encouragement',
    'Ánimo',
    paper: 'vines',
    font: 'g:Patrick Hand',
    stamp: 'leaf',
    envelope: 'sage',
    subjectEn: 'You’ve got this',
    subjectEs: 'Tú puedes',
    bodyEn: 'Before you start, I wanted to remind you: ',
    bodyEs: 'Antes de empezar, quería recordarte: ',
  ),
  LetterTemplate(
    'getwell',
    'care',
    'Get well soon',
    'Que te mejores',
    paper: 'clouds',
    font: 'g:Handlee',
    stamp: 'tea',
    envelope: 'sky',
    subjectEn: 'Get well soon',
    subjectEs: 'Que te mejores pronto',
    bodyEn: 'Rest as much as you need. Things can wait. ',
    bodyEs: 'Descansa todo lo que necesites. Lo demás puede esperar. ',
  ),
  LetterTemplate(
    'bedtime',
    'care',
    'Bedtime note',
    'Nota de buenas noches',
    paper: 'moons',
    font: 'g:Shadows Into Light',
    stamp: 'moon',
    envelope: 'navy',
    subjectEn: 'Goodnight',
    subjectEs: 'Buenas noches',
    bodyEn: 'Today is done. You did enough. Sleep well. ',
    bodyEs: 'El día ya terminó. Hiciste suficiente. Que descanses. ',
  ),
  LetterTemplate(
    'morning',
    'care',
    'Good morning',
    'Buenos días',
    paper: 'sunny',
    font: 'g:Kalam',
    stamp: 'sun',
    envelope: 'peach',
    subjectEn: 'Good morning!',
    subjectEs: '¡Buenos días!',
  ),
  LetterTemplate(
    'love',
    'care',
    'Love letter',
    'Carta de amor',
    paper: 'hearts',
    font: 'g:Homemade Apple',
    stamp: 'rose',
    envelope: 'blush',
    subjectEn: 'For you',
    subjectEs: 'Para ti',
  ),
  LetterTemplate(
    'birthday',
    'celebrate',
    'Birthday',
    'Cumpleaños',
    paper: 'floral',
    font: 'g:Gloria Hallelujah',
    stamp: 'cake',
    envelope: 'blush',
    subjectEn: 'Happy birthday!',
    subjectEs: '¡Feliz cumpleaños!',
    bodyEn:
        'Happy birthday! I hope today is gentle and full of things you love.',
    bodyEs:
        '¡Feliz cumpleaños! Ojalá hoy sea un día tranquilo y lleno de cosas que te gustan.',
  ),
  LetterTemplate(
    'splitday',
    'celebrate',
    'Anniversary',
    'Aniversario',
    paper: 'starry',
    font: 'g:Caveat',
    stamp: 'prism',
    envelope: 'lavender',
    subjectEn: 'Happy anniversary',
    subjectEs: 'Feliz aniversario',
  ),
  LetterTemplate(
    'congrats',
    'celebrate',
    'Congratulations',
    'Enhorabuena',
    paper: 'cream',
    font: 'g:Permanent Marker',
    stamp: 'balloon',
    envelope: 'peach',
    subjectEn: 'Congratulations!',
    subjectEs: '¡Enhorabuena!',
    bodyEn: 'You did it! ',
    bodyEs: '¡Lo lograste! ',
  ),
  LetterTemplate(
    'milestone',
    'celebrate',
    'Milestone',
    'Logro',
    paper: 'marble',
    font: 'g:Playfair Display',
    stamp: 'star',
    envelope: 'white',
    subjectEn: 'A milestone worth noting',
    subjectEs: 'Un logro que celebrar',
  ),
  LetterTemplate(
    'appreciation',
    'celebrate',
    'Appreciation',
    'Agradecimiento',
    paper: 'gingham',
    font: 'g:Patrick Hand',
    stamp: 'gift',
    envelope: 'blush',
    subjectEn: 'Things I appreciate about you',
    subjectEs: 'Cosas que valoro de ti',
    bodyEn: '1. \n2. \n3. ',
    bodyEs: '1. \n2. \n3. ',
  ),
  LetterTemplate(
    'welcome',
    'system',
    'Welcome',
    'Bienvenida',
    paper: 'clouds',
    font: 'g:Kalam',
    stamp: 'house',
    envelope: 'sage',
    subjectEn: 'Welcome',
    subjectEs: 'Bienvenida',
    bodyEn:
        'Welcome. You don’t need to have anything figured out. Here are a few things that might help: ',
    bodyEs:
        'Bienvenido/a. No necesitas tenerlo todo claro. Aquí van algunas cosas que pueden ayudar: ',
  ),
  LetterTemplate(
    'futureself',
    'system',
    'To future us',
    'A nosotros en el futuro',
    paper: 'aged',
    font: 'g:Special Elite',
    stamp: 'candle',
    envelope: 'kraft',
    subjectEn: 'To whoever reads this later',
    subjectEs: 'Para quien lea esto más adelante',
    bodyEn: 'Right now, things look like this: ',
    bodyEs: 'Ahora mismo, las cosas están así: ',
  ),
  LetterTemplate(
    'pastself',
    'system',
    'To past us',
    'A nosotros en el pasado',
    paper: 'aged',
    font: 'g:Special Elite',
    stamp: 'book',
    envelope: 'kraft',
    subjectEn: 'Looking back',
    subjectEs: 'Mirando atrás',
  ),
  LetterTemplate(
    'intro',
    'system',
    'Introducing myself',
    'Presentarme',
    paper: 'dots',
    font: 'g:Architects Daughter',
    stamp: 'butterfly',
    envelope: 'sky',
    subjectEn: 'Hi, it’s me',
    subjectEs: 'Hola, soy yo',
    bodyEn: 'I thought I’d introduce myself. A few things about me: ',
    bodyEs: 'Pensé en presentarme. Algunas cosas sobre mí: ',
  ),
  LetterTemplate(
    'handoff',
    'system',
    'Notes for the next fronter',
    'Notas para quien venga',
    paper: 'grid',
    font: 'g:Courier Prime',
    stamp: 'none',
    envelope: 'white',
    subjectEn: 'Notes for whoever is next',
    subjectEs: 'Notas para quien venga después',
    bodyEn: 'Things to know:\n- \n\nStill to do:\n- ',
    bodyEs: 'Cosas que saber:\n- \n\nPendiente:\n- ',
  ),
  LetterTemplate(
    'rules',
    'system',
    'House agreements',
    'Acuerdos de la casa',
    paper: 'lined',
    font: 'g:Kalam',
    stamp: 'house',
    envelope: 'cream',
    subjectEn: 'Our agreements',
    subjectEs: 'Nuestros acuerdos',
  ),
  LetterTemplate(
    'goodbye',
    'system',
    'See you later',
    'Hasta luego',
    paper: 'starry',
    font: 'g:Caveat',
    stamp: 'moon',
    envelope: 'navy',
    subjectEn: 'Until next time',
    subjectEs: 'Hasta la próxima',
    bodyEn: 'Whenever you’re back, we’ll be here. ',
    bodyEs: 'Cuando vuelvas, aquí estaremos. ',
  ),
  LetterTemplate(
    'spring',
    'seasons',
    'Spring',
    'Primavera',
    paper: 'floral',
    font: 'g:Indie Flower',
    stamp: 'blossom',
    envelope: 'blush',
    subjectEn: 'Hello, spring',
    subjectEs: 'Hola, primavera',
  ),
  LetterTemplate(
    'summer',
    'seasons',
    'Summer',
    'Verano',
    paper: 'ocean',
    font: 'g:Gochi Hand',
    stamp: 'shell',
    envelope: 'sky',
    subjectEn: 'Summer days',
    subjectEs: 'Días de verano',
  ),
  LetterTemplate(
    'autumn',
    'seasons',
    'Autumn',
    'Otoño',
    paper: 'leaves',
    font: 'g:Caveat',
    stamp: 'maple',
    envelope: 'peach',
    subjectEn: 'Autumn thoughts',
    subjectEs: 'Pensamientos de otoño',
  ),
  LetterTemplate(
    'winter',
    'seasons',
    'Winter',
    'Invierno',
    paper: 'snow',
    font: 'g:Kalam',
    stamp: 'snow',
    envelope: 'sky',
    subjectEn: 'Warm wishes',
    subjectEs: 'Cálidos deseos',
  ),
  LetterTemplate(
    'spooky',
    'seasons',
    'Spooky season',
    'Temporada de sustos',
    paper: 'midnight',
    font: 'g:Rock Salt',
    stamp: 'pumpkin',
    envelope: 'wine',
    subjectEn: 'Boo!',
    subjectEs: '¡Bu!',
  ),
  LetterTemplate(
    'holiday',
    'seasons',
    'Holidays',
    'Fiestas',
    paper: 'snow',
    font: 'g:Handlee',
    stamp: 'tree',
    envelope: 'forest',
    subjectEn: 'Happy holidays',
    subjectEs: 'Felices fiestas',
  ),
];

/// The design fields stored on a letter. All optional, so letters written
/// before the studio existed render as before.
class LetterDesign {
  const LetterDesign({
    this.paper = 'plain',
    this.font,
    this.stamp,
    this.envelope,
  });
  final String paper;
  final String? font, stamp, envelope;

  static LetterDesign fromFields(Map<String, dynamic> f) => LetterDesign(
    paper: '${f['paper'] ?? f['stationery'] ?? 'plain'}',
    font: f['font'] as String?,
    stamp: f['stamp'] as String?,
    envelope: f['envelope'] as String?,
  );

  Map<String, Object?> toFields() => {
    'paper': paper,
    'font': font,
    'stamp': stamp,
    'envelope': envelope,
  };

  LetterDesign copyWith({
    String? paper,
    Object? font = _keep,
    Object? stamp = _keep,
    Object? envelope = _keep,
  }) => LetterDesign(
    paper: paper ?? this.paper,
    font: font == _keep ? this.font : font as String?,
    stamp: stamp == _keep ? this.stamp : stamp as String?,
    envelope: envelope == _keep ? this.envelope : envelope as String?,
  );
}

const _keep = Object();

// ── Rendering ────────────────────────────────────────────────────────────────

class _Stamp extends StatelessWidget {
  const _Stamp(this.id, {this.size = 46});
  final String? id;
  final double size;
  @override
  Widget build(BuildContext context) {
    final s = stampById(id);
    if (s == null) return SizedBox(width: size, height: size);
    return Transform.rotate(
      angle: 0.06,
      child: CustomPaint(
        painter: _PerforationPainter(s.$3),
        child: SizedBox(
          width: size,
          height: size * 1.15,
          child: Center(
            child: Text(s.$2, style: TextStyle(fontSize: size * 0.5)),
          ),
        ),
      ),
    );
  }
}

class _PerforationPainter extends CustomPainter {
  _PerforationPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.drawRect(r, Paint()..color = Colors.white);
    canvas.drawRect(r.deflate(4), Paint()..color = color);
    final hole = Paint()..blendMode = BlendMode.clear;
    canvas.saveLayer(r.inflate(2), Paint());
    canvas.drawRect(r, Paint()..color = Colors.white);
    canvas.drawRect(r.deflate(4), Paint()..color = color);
    const step = 6.0;
    for (var x = step / 2; x < size.width; x += step) {
      canvas.drawCircle(Offset(x, 0), 1.8, hole);
      canvas.drawCircle(Offset(x, size.height), 1.8, hole);
    }
    for (var y = step / 2; y < size.height; y += step) {
      canvas.drawCircle(Offset(0, y), 1.8, hole);
      canvas.drawCircle(Offset(size.width, y), 1.8, hole);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PerforationPainter old) => old.color != color;
}

class _RulePainter extends CustomPainter {
  _RulePainter(this.rule, this.ink, this.margin, this.lineHeight);
  final PaperRule rule;
  final Color ink;
  final bool margin;
  final double lineHeight;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = ink.withValues(alpha: 0.13)
      ..strokeWidth = 1;
    switch (rule) {
      case PaperRule.none:
        break;
      case PaperRule.lined:
        for (var y = 64.0; y < size.height; y += lineHeight) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
        }
      case PaperRule.grid:
        for (var y = 0.0; y < size.height; y += 16) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
        }
        for (var x = 0.0; x < size.width; x += 16) {
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
        }
      case PaperRule.dotted:
        final d = Paint()..color = ink.withValues(alpha: 0.22);
        for (var y = 12.0; y < size.height; y += 16) {
          for (var x = 12.0; x < size.width; x += 16) {
            canvas.drawCircle(Offset(x, y), 0.9, d);
          }
        }
    }
    if (margin) {
      canvas.drawLine(
        const Offset(34, 0),
        Offset(34, size.height),
        Paint()
          ..color = const Color(0xFFE57373).withValues(alpha: 0.6)
          ..strokeWidth = 1.2,
      );
    }
  }

  @override
  bool shouldRepaint(_RulePainter old) =>
      old.rule != rule || old.ink != ink || old.margin != margin;
}

/// A letter page: paper, texture, ruling, stamp, greeting, body, sign-off.
class LetterSheet extends ConsumerWidget {
  const LetterSheet({
    super.key,
    required this.design,
    required this.to,
    required this.body,
    required this.signoff,
    this.subject,
  });
  final LetterDesign design;
  final String to;
  final String body;
  final String signoff;
  final String? subject;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(fontLoadTickProvider);
    final paper = paperById(design.paper);
    final tex = paper.texture == null ? null : scrapTextureById(paper.texture!);
    final base = PrismFonts.style(
      design.font,
      TextStyle(color: paper.ink, fontSize: 16, height: 1.6),
    );
    final lineHeight = (base.fontSize ?? 16) * (base.height ?? 1.6);
    return ClipRRect(
      borderRadius: BorderRadius.circular(paper.deckle ? 3 : 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: paper.bg,
          boxShadow: const [
            BoxShadow(
              color: Color(0x22000000),
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Stack(
          children: [
            if (tex != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: ScrapTexturePainter(
                        kind: tex.kind,
                        c1: tex.c1,
                        c2: tex.c2,
                        seed: tex.seed,
                        scale: tex.scale,
                        opacity: paper.textureOpacity,
                      ),
                    ),
                  ),
                ),
              ),
            Positioned.fill(
              child: CustomPaint(
                painter: _RulePainter(
                  paper.rule,
                  paper.ink,
                  paper.margin,
                  lineHeight,
                ),
              ),
            ),
            if (paper.deckle)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: paper.ink.withValues(alpha: 0.12),
                        width: 3,
                      ),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsets.fromLTRB(paper.margin ? 46 : 22, 20, 22, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 18),
                          child: Text(
                            to,
                            style: base.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      _Stamp(design.stamp),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(body, style: base),
                  const SizedBox(height: 14),
                  Text(
                    signoff,
                    textAlign: TextAlign.right,
                    style: base.copyWith(fontStyle: FontStyle.italic),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A closed envelope; [onOpen] runs when tapped.
class LetterEnvelope extends StatelessWidget {
  const LetterEnvelope({
    super.key,
    required this.design,
    required this.to,
    required this.from,
    this.subject,
    this.onOpen,
    this.sealed = true,
  });
  final LetterDesign design;
  final String to, from;
  final String? subject;
  final VoidCallback? onOpen;
  final bool sealed;

  @override
  Widget build(BuildContext context) {
    final color = envelopeColor(design.envelope);
    final ink = ThemeData.estimateBrightnessForColor(color) == Brightness.dark
        ? Colors.white
        : const Color(0xFF3A3328);
    final style = PrismFonts.style(
      design.font,
      TextStyle(color: ink, fontSize: 15),
    );
    return Semantics(
      button: onOpen != null,
      label: tr(
        context,
        'Envelope to $to from $from. Tap to open.',
        'Sobre para $to de $from. Toca para abrir.',
      ),
      child: GestureDetector(
        onTap: onOpen,
        child: AspectRatio(
          aspectRatio: 1.6,
          child: CustomPaint(
            painter: _EnvelopePainter(color, sealed),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Stack(
                children: [
                  Align(
                    alignment: Alignment.topRight,
                    child: _Stamp(design.stamp, size: 40),
                  ),
                  Align(
                    alignment: Alignment.topLeft,
                    child: Text(
                      '${tr(context, 'From', 'De')} $from',
                      style: style.copyWith(fontSize: 12),
                    ),
                  ),
                  Align(
                    alignment: const Alignment(0.1, 0.55),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          to,
                          style: style.copyWith(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (subject != null && subject!.isNotEmpty)
                          Text(
                            subject!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: style.copyWith(fontSize: 12),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EnvelopePainter extends CustomPainter {
  _EnvelopePainter(this.color, this.sealed);
  final Color color;
  final bool sealed;
  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(8),
    );
    canvas.drawShadow(Path()..addRRect(r), Colors.black, 3, false);
    canvas.drawRRect(r, Paint()..color = color);
    final shade = HSLColor.fromColor(color);
    final darker = shade
        .withLightness(math.max(0, shade.lightness - 0.07))
        .toColor();
    final flap = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height * 0.52)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(flap, Paint()..color = darker);
    final sides = Paint()
      ..color = darker.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height),
      Offset(size.width * 0.42, size.height * 0.48),
      sides,
    );
    canvas.drawLine(
      Offset(size.width, size.height),
      Offset(size.width * 0.58, size.height * 0.48),
      sides,
    );
    if (sealed) {
      final c = Offset(size.width / 2, size.height * 0.5);
      canvas.drawCircle(c, 13, Paint()..color = const Color(0xFFB23A48));
      canvas.drawCircle(
        c,
        9,
        Paint()
          ..color = const Color(0xFF8E2433)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    }
  }

  @override
  bool shouldRepaint(_EnvelopePainter old) =>
      old.color != color || old.sealed != sealed;
}

/// Saves what's inside [boundary] as a PNG and opens the share sheet.
Future<void> exportLetterImage(
  BuildContext context,
  GlobalKey boundary, {
  String name = 'letter',
}) async {
  try {
    final ro = boundary.currentContext?.findRenderObject();
    if (ro is! RenderRepaintBoundary) return;
    final img = await ro.toImage(pixelRatio: 3);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    if (bytes == null) return;
    final dir = await getTemporaryDirectory();
    final safe = name.replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_');
    final f = File('${dir.path}/$safe.png');
    await f.writeAsBytes(bytes.buffer.asUint8List());
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path)]));
  } catch (e) {
    if (context.mounted) {
      PrismToast.error(
        context,
        message: tr(context, 'Couldn’t export: $e', 'No se pudo exportar: $e'),
      );
    }
  }
}
