// ignore_for_file: prefer_const_constructors
// Built-in content for the Journal & Dream Journal: kinds, entry types,
// templates, banner presets, prompts, dream classifications and options.
import 'package:flutter/material.dart';

/// Record kinds. Entries keep the original `journal.entry` / `dream.entry`
/// kinds so nothing written before this version moves.
abstract final class JxKind {
  static const entry = 'journal.entry';
  static const category = 'journal.category';
  static const dream = 'dream.entry';
  static const collection = 'journal.collection';
  static const template = 'journal.template';
  static const type = 'journal.type';
  static const prompt = 'journal.prompt';
  static const reflection = 'journal.reflection';
  static const settings = 'journal.settings';
  static const filter = 'journal.filter';
  static const dreamSymbol = 'dream.symbol';
  static const dreamPerson = 'dream.person';
  static const dreamPlace = 'dream.place';
  static const dreamRecurring = 'dream.recurring';
  static const dreamCollection = 'dream.collection';
  static const dreamClass = 'dream.class';

  /// Library kinds kept when activity is reset ([category] is listed by the
  /// feature registry already).
  static const permanent = [
    collection,
    template,
    type,
    prompt,
    settings,
    filter,
    dreamSymbol,
    dreamPerson,
    dreamPlace,
    dreamRecurring,
    dreamCollection,
    dreamClass,
  ];
}

/// A built-in choice with an id, English and Spanish labels and an emoji.
class JxOption {
  const JxOption(this.id, this.en, this.es, this.emoji);
  final String id;
  final String en;
  final String es;
  final String emoji;
  String label(bool es) => es ? this.es : en;
}

String jxLabel(List<JxOption> list, String id, bool es) =>
    list.where((o) => o.id == id).firstOrNull?.label(es) ?? id;

// ── Entry types (30) ─────────────────────────────────────────────────────────

const jxEntryTypes = <JxOption>[
  JxOption('journal', 'Journal', 'Diario', '📓'),
  JxOption('diary', 'Diary', 'Diario íntimo', '📔'),
  JxOption('quick', 'Quick note', 'Nota rápida', '📝'),
  JxOption('daily', 'Daily log', 'Registro diario', '🗓️'),
  JxOption('reflection', 'Reflection', 'Reflexión', '🪞'),
  JxOption('gratitude', 'Gratitude', 'Gratitud', '🙏'),
  JxOption('braindump', 'Brain dump', 'Volcado mental', '🧠'),
  JxOption('letter', 'Letter', 'Carta', '✉️'),
  JxOption('unsent', 'Unsent letter', 'Carta sin enviar', '📪'),
  JxOption('vent', 'Vent', 'Desahogo', '🌋'),
  JxOption('checkin', 'Check-in', 'Chequeo', '✅'),
  JxOption('system', 'System note', 'Nota del sistema', '🫂'),
  JxOption('switch', 'Switch log', 'Registro de cambio', '🔁'),
  JxOption('memory', 'Memory', 'Recuerdo', '🕰️'),
  JxOption('goal', 'Goal', 'Meta', '🎯'),
  JxOption('plan', 'Plan', 'Plan', '🗺️'),
  JxOption('idea', 'Idea', 'Idea', '💡'),
  JxOption('creative', 'Creative writing', 'Escritura creativa', '✍️'),
  JxOption('poem', 'Poem', 'Poema', '🪶'),
  JxOption('story', 'Story', 'Historia', '📖'),
  JxOption('art', 'Art journal', 'Diario de arte', '🎨'),
  JxOption('travel', 'Travel', 'Viaje', '🧳'),
  JxOption('health', 'Health note', 'Nota de salud', '🩺'),
  JxOption('therapy', 'Therapy notes', 'Notas de terapia', '🛋️'),
  JxOption('learning', 'Learning', 'Aprendizaje', '📚'),
  JxOption('media', 'Book / film / music', 'Libro / película / música', '🎬'),
  JxOption('recipe', 'Recipe / food', 'Receta / comida', '🍲'),
  JxOption('milestone', 'Milestone', 'Hito', '🏆'),
  JxOption('event', 'Event', 'Evento', '🎉'),
  JxOption('other', 'Other', 'Otro', '🔖'),
];

// ── Moods, weather, energy, wellbeing ────────────────────────────────────────

const jxWeather = <JxOption>[
  JxOption('sunny', 'Sunny', 'Soleado', '☀️'),
  JxOption('cloudy', 'Cloudy', 'Nublado', '☁️'),
  JxOption('rain', 'Rain', 'Lluvia', '🌧️'),
  JxOption('storm', 'Storm', 'Tormenta', '⛈️'),
  JxOption('snow', 'Snow', 'Nieve', '❄️'),
  JxOption('fog', 'Fog', 'Niebla', '🌫️'),
  JxOption('wind', 'Windy', 'Ventoso', '🌬️'),
  JxOption('hot', 'Hot', 'Caluroso', '🥵'),
  JxOption('cold', 'Cold', 'Frío', '🥶'),
  JxOption('night', 'Clear night', 'Noche despejada', '🌙'),
];

const jxActivities = <JxOption>[
  JxOption('work', 'Work', 'Trabajo', '💼'),
  JxOption('school', 'School', 'Escuela', '🎒'),
  JxOption('rest', 'Rest', 'Descanso', '🛌'),
  JxOption('exercise', 'Exercise', 'Ejercicio', '🏃'),
  JxOption('social', 'Social', 'Social', '🧑‍🤝‍🧑'),
  JxOption('chores', 'Chores', 'Tareas', '🧹'),
  JxOption('creative', 'Creating', 'Crear', '🎨'),
  JxOption('gaming', 'Gaming', 'Videojuegos', '🎮'),
  JxOption('reading', 'Reading', 'Leer', '📚'),
  JxOption('outdoors', 'Outdoors', 'Aire libre', '🌳'),
  JxOption('cooking', 'Cooking', 'Cocinar', '🍳'),
  JxOption('appointment', 'Appointment', 'Cita', '📋'),
  JxOption('travel', 'Travel', 'Viaje', '🚆'),
  JxOption('selfcare', 'Self-care', 'Autocuidado', '🛁'),
];

const jxWellbeing = <JxOption>[
  JxOption('sleep', 'Slept well', 'Dormí bien', '😴'),
  JxOption('ate', 'Ate regularly', 'Comí con regularidad', '🍽️'),
  JxOption('water', 'Drank water', 'Tomé agua', '💧'),
  JxOption('meds', 'Took meds', 'Tomé medicación', '💊'),
  JxOption('moved', 'Moved my body', 'Me moví', '🤸'),
  JxOption('outside', 'Went outside', 'Salí', '🌤️'),
  JxOption('talked', 'Talked to someone', 'Hablé con alguien', '💬'),
  JxOption('rested', 'Took a break', 'Tomé un descanso', '☕'),
];

const jxSensations = <JxOption>[
  JxOption('calm', 'Calm', 'Calma', '🌊'),
  JxOption('tense', 'Tense', 'Tensión', '🪨'),
  JxOption('tired', 'Tired', 'Cansancio', '🥱'),
  JxOption('restless', 'Restless', 'Inquietud', '🐝'),
  JxOption('foggy', 'Foggy', 'Niebla mental', '🌫️'),
  JxOption('pain', 'Pain', 'Dolor', '🤕'),
  JxOption('warm', 'Warm', 'Calor', '🔥'),
  JxOption('light', 'Light', 'Ligereza', '🪽'),
  JxOption('heavy', 'Heavy', 'Pesadez', '🧱'),
  JxOption('numb', 'Numb', 'Entumecimiento', '🧊'),
];

/// The metadata sections an entry can show. Each can be hidden in settings.
const jxMetaFields = <JxOption>[
  JxOption('title', 'Title', 'Título', '🔤'),
  JxOption('authors', 'Authors', 'Autores', '✍️'),
  JxOption('date', 'Date & time', 'Fecha y hora', '🗓️'),
  JxOption('type', 'Entry type', 'Tipo de entrada', '🏷️'),
  JxOption('mood', 'Mood', 'Ánimo', '🙂'),
  JxOption('intensity', 'Intensity', 'Intensidad', '📶'),
  JxOption('energy', 'Energy', 'Energía', '⚡'),
  JxOption('weather', 'Weather', 'Clima', '⛅'),
  JxOption('location', 'Location', 'Lugar', '📍'),
  JxOption('activities', 'Activities', 'Actividades', '🏃'),
  JxOption('people', 'People', 'Personas', '🧑‍🤝‍🧑'),
  JxOption('fronting', 'Fronting', 'Al frente', '🫂'),
  JxOption('sensations', 'Sensations', 'Sensaciones', '🫀'),
  JxOption('wellbeing', 'Wellbeing', 'Bienestar', '🌱'),
  JxOption('tags', 'Tags', 'Etiquetas', '#️⃣'),
  JxOption('collections', 'Collections', 'Colecciones', '🗂️'),
  JxOption('custom', 'Custom fields', 'Campos personalizados', '🧩'),
  JxOption('cw', 'Content warnings', 'Advertencias', '⚠️'),
  JxOption('privacy', 'Privacy', 'Privacidad', '🔒'),
];

// ── Layouts (10) ─────────────────────────────────────────────────────────────

enum JxLayout {
  timeline('Timeline', 'Línea de tiempo', Icons.view_agenda_outlined),
  diary('Classic diary', 'Diario clásico', Icons.menu_book_outlined),
  gallery('Gallery', 'Galería', Icons.grid_view_outlined),
  compact('Compact', 'Compacto', Icons.view_headline),
  scrapbook('Scrapbook', 'Álbum', Icons.auto_awesome_mosaic_outlined),
  calendar('Calendar', 'Calendario', Icons.calendar_month_outlined),
  notebook('Notebook', 'Cuaderno', Icons.sticky_note_2_outlined),
  magazine('Magazine', 'Revista', Icons.newspaper_outlined),
  headmate('By headmate', 'Por integrante', Icons.groups_outlined),
  collections('By collection', 'Por colección', Icons.folder_outlined);

  const JxLayout(this.en, this.es, this.icon);
  final String en;
  final String es;
  final IconData icon;
  String label(bool es) => es ? this.es : en;
  static JxLayout named(String? n) => values.where((v) => v.name == n).firstOrNull ?? timeline;
}

enum JxSort {
  newest('Newest', 'Más recientes'),
  oldest('Oldest', 'Más antiguas'),
  edited('Recently edited', 'Editadas recientemente'),
  alpha('A–Z', 'A–Z'),
  longest('Longest', 'Más largas'),
  shortest('Shortest', 'Más cortas'),
  author('Author', 'Autor'),
  custom('Custom order', 'Orden personalizado');

  const JxSort(this.en, this.es);
  final String en;
  final String es;
  String label(bool es) => es ? this.es : en;
  static JxSort named(String? n) => values.where((v) => v.name == n).firstOrNull ?? newest;
}

// ── Quick actions ────────────────────────────────────────────────────────────

class JxAction {
  const JxAction(this.id, this.en, this.es, this.icon);
  final String id;
  final String en;
  final String es;
  final IconData icon;
  String label(bool es) => es ? this.es : en;
}

const jxJournalActions = <JxAction>[
  JxAction('new', 'New Entry', 'Nueva entrada', Icons.edit_outlined),
  JxAction('quick', 'Quick Note', 'Nota rápida', Icons.bolt_outlined),
  JxAction('voice', 'Voice Note', 'Nota de voz', Icons.mic_none),
  JxAction('media', 'Add Media', 'Añadir media', Icons.image_outlined),
  JxAction('prompt', 'Use Prompt', 'Usar consigna', Icons.lightbulb_outline),
  JxAction('templates', 'Templates', 'Plantillas', Icons.description_outlined),
  JxAction('draw', 'Draw', 'Dibujar', Icons.brush_outlined),
  JxAction('random', 'Random Entry', 'Entrada al azar', Icons.casino_outlined),
  JxAction('draft', 'Continue Draft', 'Seguir borrador', Icons.history_edu_outlined),
  JxAction('letter', 'Letter', 'Carta', Icons.mail_outline),
  JxAction('gratitude', 'Gratitude', 'Gratitud', Icons.favorite_border),
  JxAction('braindump', 'Brain Dump', 'Volcado mental', Icons.psychology_outlined),
];

const jxDreamActions = <JxAction>[
  JxAction('log', 'Log Dream', 'Registrar sueño', Icons.nightlight_outlined),
  JxAction('quick', 'Quick Dream Log', 'Registro rápido', Icons.bolt_outlined),
  JxAction('voice', 'Voice Log', 'Registro de voz', Icons.mic_none),
  JxAction('fragment', 'Fragment', 'Fragmento', Icons.blur_on),
  JxAction('media', 'Add Media', 'Añadir media', Icons.image_outlined),
  JxAction('draw', 'Draw', 'Dibujar', Icons.brush_outlined),
  JxAction('reflect', 'Reflect', 'Reflexionar', Icons.self_improvement),
  JxAction('guide', 'Dream Guide', 'Guía de sueños', Icons.auto_stories_outlined),
  JxAction('draft', 'Continue Draft', 'Seguir borrador', Icons.history_edu_outlined),
  JxAction('random', 'Random', 'Al azar', Icons.casino_outlined),
];

const jxPlaceholders = <String>[
  "What's on your mind?",
  'How is everyone doing today?',
  'Write anything — it stays here.',
  'One sentence is enough.',
  'What do you want to remember about today?',
];

// ── Banner presets (33) ──────────────────────────────────────────────────────

class JxBannerPreset {
  const JxBannerPreset(this.id, this.name, this.colors, this.stickers, {this.dark = true});
  final String id;
  final String name;
  final List<int> colors;
  final List<String> stickers;

  /// Whether text on this preset should be light.
  final bool dark;
}

/// Gradient presets. These are decorative choices the user opts into; the
/// default banner follows the app theme.
const jxBannerPresets = <JxBannerPreset>[
  JxBannerPreset('cozy', 'Cozy bedroom', [0xFF5B3A4A, 0xFFB7797F, 0xFFE9C9A8], ['🛏️', '🕯️', '🧸']),
  JxBannerPreset('rainy', 'Rainy evening', [0xFF283048, 0xFF4B5D78, 0xFF859398], ['🌧️', '☔', '🫖']),
  JxBannerPreset('celestial', 'Celestial', [0xFF141E46, 0xFF3D2C8D, 0xFF916BBF], ['🌙', '✨', '⭐']),
  JxBannerPreset('ocean', 'Ocean', [0xFF0F3D5E, 0xFF1C7C9C, 0xFF7FD1C7], ['🌊', '🐚', '🐠']),
  JxBannerPreset(
    'cottage',
    'Cottagecore',
    [0xFF6B8F5E, 0xFFB5C99A, 0xFFF3E9D2],
    ['🌼', '🍄', '🧺'],
    dark: false,
  ),
  JxBannerPreset('darkacad', 'Dark academia', [0xFF2B1D14, 0xFF5C4033, 0xFF8B6B4A], ['📜', '🕯️', '🖋️']),
  JxBannerPreset(
    'lightacad',
    'Light academia',
    [0xFFE8DCC8, 0xFFD4BFA0, 0xFFB89F7E],
    ['📚', '☕', '🏛️'],
    dark: false,
  ),
  JxBannerPreset('minimal', 'Minimalist', [0xFFECECEC, 0xFFDADADA, 0xFFC4C4C4], ['▫️'], dark: false),
  JxBannerPreset('botanical', 'Botanical', [0xFF1E4D2B, 0xFF3E7C47, 0xFF9BC59D], ['🌿', '🪴', '🍃']),
  JxBannerPreset('cyber', 'Cyberpunk', [0xFF0D0221, 0xFF7A04EB, 0xFFFF2A6D], ['🌃', '💾', '⚡']),
  JxBannerPreset('retro', 'Retro', [0xFFF4A261, 0xFFE76F51, 0xFF264653], ['📻', '🕹️', '🌅']),
  JxBannerPreset('y2k', 'Y2K', [0xFFB8F2E6, 0xFFAED9E0, 0xFFFFA6C1], ['💿', '🦋', '💖'], dark: false),
  JxBannerPreset(
    'dreamcore',
    'Dreamcore',
    [0xFFB5A8E0, 0xFFF5C2E7, 0xFFFDF0D5],
    ['☁️', '🌈', '👁️'],
    dark: false,
  ),
  JxBannerPreset('space', 'Deep space', [0xFF000814, 0xFF001D3D, 0xFF003566], ['🪐', '🚀', '🌌']),
  JxBannerPreset('vintage', 'Vintage diary', [0xFF7F5539, 0xFFB08968, 0xFFE6CCB2], ['🗝️', '✒️', '🥀']),
  JxBannerPreset('spring', 'Spring', [0xFFFFC8DD, 0xFFBDE0FE, 0xFFCDEAC0], ['🌸', '🐣', '🌷'], dark: false),
  JxBannerPreset('summer', 'Summer', [0xFFFFB703, 0xFFFB8500, 0xFF219EBC], ['🌻', '🍉', '🏖️']),
  JxBannerPreset('autumn', 'Autumn', [0xFF7F2704, 0xFFC4561D, 0xFFE9A03B], ['🍂', '🎃', '🍁']),
  JxBannerPreset('winter', 'Winter', [0xFF1D3557, 0xFF457B9D, 0xFFA8DADC], ['❄️', '⛄', '🧣']),
  JxBannerPreset('coffee', 'Coffee shop', [0xFF3E2723, 0xFF6D4C41, 0xFFA1887F], ['☕', '🥐', '🎶']),
  JxBannerPreset('library', 'Library', [0xFF2C1810, 0xFF4E342E, 0xFF795548], ['📚', '🪑', '🔖']),
  JxBannerPreset('zen', 'Japanese garden', [0xFF3A5A40, 0xFF588157, 0xFFDDA15E], ['🎋', '🏯', '🪷']),
  JxBannerPreset('pastel', 'Pastel', [0xFFFDE2E4, 0xFFE2ECE9, 0xFFDFE7FD], ['🍬', '🎀', '🫧'], dark: false),
  JxBannerPreset('grunge', 'Grunge', [0xFF1B1B1B, 0xFF3A3A3A, 0xFF5E503F], ['🎸', '🖤', '⛓️']),
  JxBannerPreset('gothic', 'Gothic', [0xFF10002B, 0xFF3C096C, 0xFF5A189A], ['🦇', '🥀', '🕸️']),
  JxBannerPreset('forest', 'Forest', [0xFF081C15, 0xFF1B4332, 0xFF40916C], ['🌲', '🦌', '🍄']),
  JxBannerPreset('underwater', 'Underwater', [0xFF03045E, 0xFF0077B6, 0xFF48CAE4], ['🐙', '🫧', '🐋']),
  JxBannerPreset('citynight', 'City nightlife', [0xFF14213D, 0xFF3A0CA3, 0xFFF72585], ['🌆', '🎷', '🚕']),
  JxBannerPreset(
    'scrapbook',
    'Scrapbook',
    [0xFFF6E7CB, 0xFFE8C2A8, 0xFFD4A5A5],
    ['📎', '✂️', '🧷'],
    dark: false,
  ),
  JxBannerPreset(
    'notebook',
    'Handwritten notebook',
    [0xFFFFFDF5, 0xFFF1EBDD, 0xFFDCD3C1],
    ['✏️', '📒'],
    dark: false,
  ),
  JxBannerPreset('sunset', 'Sunset', [0xFF355070, 0xFFB56576, 0xFFEAAC8B], ['🌇', '🕊️']),
  JxBannerPreset('aurora', 'Aurora', [0xFF0B132B, 0xFF1C7C54, 0xFF73E2A7], ['🌌', '🦊']),
  JxBannerPreset('lavender', 'Lavender field', [0xFF5E548E, 0xFF9F86C0, 0xFFE0B1CB], ['💜', '🐝']),
];

JxBannerPreset? jxBannerPreset(String? id) => jxBannerPresets.where((p) => p.id == id).firstOrNull;

// ── Templates (55) ───────────────────────────────────────────────────────────

class JxTemplate {
  const JxTemplate(this.id, this.category, this.name, this.emoji, this.type, this.body);
  final String id;
  final String category;
  final String name;
  final String emoji;
  final String type;
  final String body;
}

const jxTemplateCategories = <JxOption>[
  JxOption('daily', 'Daily', 'Diario', '🗓️'),
  JxOption('emotional', 'Emotional', 'Emocional', '💗'),
  JxOption('system', 'System', 'Sistema', '🫂'),
  JxOption('creative', 'Creative', 'Creativo', '🎨'),
  JxOption('lifestyle', 'Lifestyle', 'Estilo de vida', '🌱'),
  JxOption('custom', 'My templates', 'Mis plantillas', '⭐'),
];

String _q(List<String> qs) => qs.map((q) => '### $q\n\n').join();

final jxBuiltinTemplates = <JxTemplate>[
  // Daily (11)
  JxTemplate(
    't.morning',
    'daily',
    'Morning pages',
    '🌅',
    'daily',
    _q(['How did I wake up?', 'What is on my mind?', 'One thing I want from today']),
  ),
  JxTemplate(
    't.evening',
    'daily',
    'Evening wind-down',
    '🌙',
    'daily',
    _q(['What happened today?', 'What went well?', 'What can I let go of tonight?']),
  ),
  JxTemplate('t.dailylog', 'daily', 'Daily log', '🗓️', 'daily', _q(['Highlights', 'Lowlights', 'Notes'])),
  JxTemplate('t.threethings', 'daily', 'Three good things', '✨', 'gratitude', '1. \n2. \n3. \n'),
  JxTemplate('t.todo', 'daily', 'Daily checklist', '☑️', 'plan', '- [ ] \n- [ ] \n- [ ] \n'),
  JxTemplate(
    't.weekly',
    'daily',
    'Weekly review',
    '📅',
    'reflection',
    _q(['Wins this week', 'What was hard', 'What I learned', 'Focus for next week']),
  ),
  JxTemplate(
    't.monthly',
    'daily',
    'Monthly review',
    '🗓️',
    'reflection',
    _q(['How this month felt', 'Moments to keep', 'What changed', 'Hopes for next month']),
  ),
  JxTemplate(
    't.yearly',
    'daily',
    'Year in review',
    '🎆',
    'reflection',
    _q(['Biggest moments', 'People who mattered', 'What I am proud of', 'What I carry into next year']),
  ),
  JxTemplate('t.onesentence', 'daily', 'One-sentence day', '✏️', 'quick', 'Today in one sentence: '),
  JxTemplate(
    't.timeblock',
    'daily',
    'Day timeline',
    '⏱️',
    'daily',
    '| Time | What happened |\n| --- | --- |\n| Morning | |\n| Afternoon | |\n| Evening | |\n',
  ),
  JxTemplate(
    't.lowenergy',
    'daily',
    'Low-energy check-in',
    '🔋',
    'checkin',
    _q(['Energy right now (1–5)', 'One small need', 'One kind thing I can do']),
  ),
  // Emotional (11)
  JxTemplate(
    't.gratitude',
    'emotional',
    'Gratitude journal',
    '🙏',
    'gratitude',
    _q(['I am grateful for', 'Someone I appreciate', 'A small comfort today']),
  ),
  JxTemplate(
    't.vent',
    'emotional',
    'Vent space',
    '🌋',
    'vent',
    _q(['What happened', 'How it made me feel', 'What I need right now']),
  ),
  JxTemplate(
    't.feelings',
    'emotional',
    'Feelings wheel',
    '🎡',
    'checkin',
    _q(['Main feeling', 'Underneath it', 'Where I feel it in my body']),
  ),
  JxTemplate(
    't.anxiety',
    'emotional',
    'Worry unpacking',
    '🌀',
    'reflection',
    _q(['The worry', 'Evidence for', 'Evidence against', 'A kinder way to see it']),
  ),
  JxTemplate(
    't.selfcomp',
    'emotional',
    'Self-compassion',
    '🤍',
    'reflection',
    _q(['What is hurting', 'What I would tell a friend', 'Something gentle I can do']),
  ),
  JxTemplate(
    't.trigger',
    'emotional',
    'Trigger log',
    '⚠️',
    'health',
    _q(['What happened before', 'What I noticed', 'What helped', 'What I might try next time']),
  ),
  JxTemplate(
    't.win',
    'emotional',
    'Wins & proud moments',
    '🏅',
    'milestone',
    _q(['What I did', 'Why it matters', 'Who I want to share it with']),
  ),
  JxTemplate(
    't.grief',
    'emotional',
    'Grief & missing',
    '🕊️',
    'memory',
    _q(['Who or what I miss', 'A memory I want to keep', 'What I want them to know']),
  ),
  JxTemplate(
    't.anger',
    'emotional',
    'Anger release',
    '🔥',
    'vent',
    _q(['What made me angry', 'What boundary was crossed', 'What I want to happen']),
  ),
  JxTemplate(
    't.calm',
    'emotional',
    'Grounding page',
    '🌿',
    'checkin',
    _q([
      '5 things I can see',
      '4 things I can touch',
      '3 things I can hear',
      '2 things I can smell',
      '1 thing I can taste',
    ]),
  ),
  JxTemplate(
    't.affirm',
    'emotional',
    'Affirmations',
    '💬',
    'reflection',
    '- I am \n- I can \n- I deserve \n',
  ),
  // System (11)
  JxTemplate(
    't.syscheck',
    'system',
    'System check-in',
    '🫂',
    'system',
    _q(['Who is around?', 'How is everyone?', 'Any needs or requests?', 'Notes for later']),
  ),
  JxTemplate(
    't.switch',
    'system',
    'Switch log',
    '🔁',
    'switch',
    _q(['Who was fronting', 'Who is fronting now', 'What was happening', 'How the switch felt']),
  ),
  JxTemplate(
    't.meeting',
    'system',
    'System meeting',
    '🪑',
    'system',
    _q(['Who attended', 'Topics', 'Decisions', 'Follow-ups']),
  ),
  JxTemplate(
    't.intro',
    'system',
    'Headmate introduction',
    '👋',
    'system',
    _q(['Name / names', 'Pronouns', 'What I like', 'What I want others to know']),
  ),
  JxTemplate(
    't.handover',
    'system',
    'Front handover note',
    '📨',
    'letter',
    _q(['What happened while I was here', 'Things to remember', 'Unfinished tasks']),
  ),
  JxTemplate(
    't.innerworld',
    'system',
    'Inner world notes',
    '🏞️',
    'system',
    _q(['Place', 'What it looks like', 'Who spends time here', 'Changes noticed']),
  ),
  JxTemplate(
    't.lostime',
    'system',
    'Lost time notes',
    '⏳',
    'system',
    _q(['Last thing I remember', 'What I found when I came back', 'Clues and notes']),
  ),
  JxTemplate('t.letterto', 'system', 'Letter to a headmate', '💌', 'letter', 'Dear ,\n\n\n\nWith care,\n'),
  JxTemplate(
    't.agreements',
    'system',
    'System agreements',
    '🤝',
    'system',
    _q(['Agreement', 'Why it matters', 'Who agreed']),
  ),
  JxTemplate(
    't.cofront',
    'system',
    'Co-fronting notes',
    '👥',
    'system',
    _q(['Who was co-fronting', 'How it felt', 'What worked together']),
  ),
  JxTemplate(
    't.littles',
    'system',
    'Little-friendly page',
    '🧸',
    'system',
    _q(['Today I felt', 'Something fun', 'Something I want']),
  ),
  // Creative (11)
  JxTemplate('t.poem', 'creative', 'Poem draft', '🪶', 'poem', '# Untitled\n\n\n'),
  JxTemplate(
    't.story',
    'creative',
    'Story seed',
    '📖',
    'story',
    _q(['Characters', 'Setting', 'The problem', 'Opening line']),
  ),
  JxTemplate(
    't.freewrite',
    'creative',
    'Ten-minute freewrite',
    '⌛',
    'creative',
    'Write without stopping. Start here: ',
  ),
  JxTemplate(
    't.artjournal',
    'creative',
    'Art journal page',
    '🎨',
    'art',
    _q(['What I made', 'Materials', 'How it felt to make']),
  ),
  JxTemplate(
    't.idea',
    'creative',
    'Idea capture',
    '💡',
    'idea',
    _q(['The idea', 'Why it excites me', 'Next small step']),
  ),
  JxTemplate('t.lyrics', 'creative', 'Song lyrics', '🎵', 'creative', '**Verse 1**\n\n\n**Chorus**\n\n\n'),
  JxTemplate(
    't.worldbuild',
    'creative',
    'Worldbuilding',
    '🗺️',
    'creative',
    _q(['Place name', 'Culture', 'Rules and magic', 'History']),
  ),
  JxTemplate(
    't.character',
    'creative',
    'Character sheet',
    '🎭',
    'creative',
    '| | |\n| --- | --- |\n| Name | |\n| Age | |\n| Wants | |\n| Fears | |\n',
  ),
  JxTemplate(
    't.collage',
    'creative',
    'Collage page',
    '🧩',
    'art',
    'Add images below, then write what ties them together.\n\n',
  ),
  JxTemplate(
    't.photo',
    'creative',
    'Photo diary',
    '📷',
    'memory',
    _q(['The photo', 'Where and when', 'Why I took it']),
  ),
  JxTemplate('t.letterfuture', 'creative', 'Letter to future self', '📬', 'letter', 'Dear future us,\n\n\n'),
  // Lifestyle (11)
  JxTemplate(
    't.travel',
    'lifestyle',
    'Travel log',
    '🧳',
    'travel',
    _q(['Where', 'What we did', 'Favourite moment', 'Food we tried']),
  ),
  JxTemplate(
    't.reading',
    'lifestyle',
    'Reading notes',
    '📚',
    'media',
    _q(['Title and author', 'Favourite quote', 'What I think']),
  ),
  JxTemplate(
    't.film',
    'lifestyle',
    'Film / show review',
    '🎬',
    'media',
    _q(['Title', 'Rating', 'What stayed with me']),
  ),
  JxTemplate(
    't.recipe',
    'lifestyle',
    'Recipe card',
    '🍲',
    'recipe',
    '### Ingredients\n\n- \n\n### Steps\n\n1. \n',
  ),
  JxTemplate(
    't.health',
    'lifestyle',
    'Health notes',
    '🩺',
    'health',
    _q(['Symptoms', 'What I tried', 'Questions for my doctor']),
  ),
  JxTemplate(
    't.therapy',
    'lifestyle',
    'Therapy session',
    '🛋️',
    'therapy',
    _q(['Topics discussed', 'Insights', 'Homework', 'For next time']),
  ),
  JxTemplate(
    't.goals',
    'lifestyle',
    'Goal planning',
    '🎯',
    'goal',
    _q(['Goal', 'Why it matters', 'Steps', 'What might get in the way']),
  ),
  JxTemplate(
    't.habit',
    'lifestyle',
    'Habit reflection',
    '🔄',
    'reflection',
    _q(['Habit', 'How it went', 'What made it easier or harder']),
  ),
  JxTemplate(
    't.budget',
    'lifestyle',
    'Money reflection',
    '💰',
    'reflection',
    _q(['Spending I feel good about', 'Spending to rethink', 'Plans']),
  ),
  JxTemplate(
    't.learning',
    'lifestyle',
    'Learning log',
    '🧠',
    'learning',
    _q(['What I learned', 'How I will use it', 'Questions']),
  ),
  JxTemplate(
    't.selfcare',
    'lifestyle',
    'Self-care plan',
    '🛁',
    'plan',
    '- [ ] Rest\n- [ ] Food\n- [ ] Water\n- [ ] Something fun\n',
  ),
];

// ── Prompts (216 in 18 categories) ───────────────────────────────────────────

class JxPrompt {
  const JxPrompt(this.id, this.category, this.text, {this.depth = 1});
  final String id;
  final String category;
  final String text;

  /// 1 = light, 2 = medium, 3 = deep.
  final int depth;
}

const jxPromptCategories = <JxOption>[
  JxOption('daily', 'Daily life', 'Vida diaria', '☀️'),
  JxOption('gratitude', 'Gratitude', 'Gratitud', '🙏'),
  JxOption('feelings', 'Feelings', 'Sentimientos', '💗'),
  JxOption('self', 'Self-discovery', 'Autoconocimiento', '🪞'),
  JxOption('system', 'System & headmates', 'Sistema e integrantes', '🫂'),
  JxOption('memories', 'Memories', 'Recuerdos', '🕰️'),
  JxOption('relationships', 'Relationships', 'Relaciones', '💞'),
  JxOption('goals', 'Goals & growth', 'Metas y crecimiento', '🎯'),
  JxOption('creative', 'Creativity', 'Creatividad', '🎨'),
  JxOption('dreams', 'Dreams', 'Sueños', '🌙'),
  JxOption('body', 'Body & health', 'Cuerpo y salud', '🫀'),
  JxOption('comfort', 'Comfort', 'Consuelo', '🧸'),
  JxOption('values', 'Values', 'Valores', '🧭'),
  JxOption('future', 'Future', 'Futuro', '🔭'),
  JxOption('nature', 'Nature & senses', 'Naturaleza y sentidos', '🌿'),
  JxOption('fun', 'Just for fun', 'Por diversión', '🎈'),
  JxOption('hard', 'Hard days', 'Días difíciles', '🌧️'),
  JxOption('reflection', 'Reflection', 'Reflexión', '🔍'),
];

const _promptBank = <String, List<String>>{
  'daily': [
    'What was the best part of today?',
    'Describe your morning in five words.',
    'What surprised you today?',
    'What did you eat today, and did you enjoy it?',
    'What is one thing you finished today?',
    'What did you put off, and why?',
    'Who did you talk to today?',
    'What made you laugh recently?',
    'What would make tomorrow a little easier?',
    'What sounds did you notice today?',
    'Where did you spend most of your time today?',
    'What is one thing you want to remember from this week?',
  ],
  'gratitude': [
    'Name three small things you are thankful for.',
    'Who made your life easier this week?',
    'What is something you own that you love?',
    'What about your body are you grateful for today?',
    'Which song are you grateful exists?',
    'What is a comfort you often overlook?',
    'Which past version of you deserves thanks?',
    'What place are you glad you know?',
    'What skill are you glad to have?',
    'What kindness did you receive recently?',
    'What made today better than it could have been?',
    'What are you looking forward to?',
  ],
  'feelings': [
    'How are you feeling right now, honestly?',
    'What emotion has visited most this week?',
    'Where do you feel stress in your body?',
    'What does calm feel like for you?',
    'What feeling is hard for you to name?',
    'When did you last feel truly safe?',
    'What is something you are anxious about?',
    'What would you say to your feelings if they were a person?',
    'What feeling do you want more of?',
    'Describe your mood as weather.',
    'What helped when you felt low recently?',
    'What emotion are you avoiding?',
  ],
  'self': [
    'What are three words that describe you today?',
    'What do you like about yourself?',
    'What is something you have changed your mind about?',
    'What are you curious about lately?',
    'What do you need more of?',
    'What do you need less of?',
    'What does a perfect day look like for you?',
    'What boundaries matter to you?',
    'What makes you feel most like yourself?',
    'What is a habit you are proud of?',
    'What are you still learning about yourself?',
    'What would you tell your younger self?',
  ],
  'system': [
    'Who has been around lately?',
    'What would help everyone feel heard?',
    'Is there a headmate you would like to know better?',
    'What does your inner world look like today?',
    'What helps switches go more gently?',
    'Write a note to whoever fronts next.',
    'What do different headmates enjoy doing?',
    'What agreement would make life easier?',
    'How does co-fronting feel for you?',
    'What do you appreciate about someone in the system?',
    'What would a system celebration look like?',
    'What needs does a quieter headmate have?',
  ],
  'memories': [
    'What is a favourite childhood smell?',
    'Describe a place you loved as a kid.',
    'What is a memory that makes you smile?',
    'Who taught you something important?',
    'What is the best gift you ever received?',
    'Describe a meal you remember well.',
    'What did you love doing a year ago?',
    'What is a song tied to a memory?',
    'What is a moment you felt brave?',
    'What did a typical weekend look like when you were younger?',
    'What is a memory you want to keep safe?',
    'Which holiday stands out?',
  ],
  'relationships': [
    'Who do you feel safest with?',
    'What do you value in a friend?',
    'Who would you like to reconnect with?',
    'What is a conversation you want to have?',
    'How do you like to be cared for?',
    'How do you show care to others?',
    'What relationship has grown recently?',
    'What do you need from the people around you?',
    'Who inspires you?',
    'What does a good apology look like to you?',
    'What is a boundary you set and kept?',
    'Write a thank-you to someone.',
  ],
  'goals': [
    'What is one goal for this month?',
    'What small step can you take tomorrow?',
    'What is getting in the way?',
    'What would you try if you could not fail?',
    'What does progress look like for you?',
    'What habit do you want to build?',
    'What did you achieve that once felt impossible?',
    'What skill do you want to learn?',
    'What are you ready to stop doing?',
    'Who could help you with a goal?',
    'How will you celebrate your next win?',
    'What does rest have to do with your goals?',
  ],
  'creative': [
    'Write about a door that should not be opened.',
    'Describe a colour without naming it.',
    'Invent a holiday and how it is celebrated.',
    'Write a letter from your pet, or an imaginary one.',
    'Describe a city in the clouds.',
    'Write six words that tell a story.',
    'What would your theme song sound like?',
    'Write a poem about a mundane object.',
    'Describe a creature only you can see.',
    'Write a scene in a café at midnight.',
    'If today were a painting, what would it look like?',
    'Rewrite a fairy tale with a new ending.',
  ],
  'dreams': [
    'What do you remember from last night?',
    'Is there a dream you never forgot?',
    'What places keep appearing in your dreams?',
    'Who shows up in your dreams often?',
    'How did you feel when you woke up?',
    'What would you like to dream about?',
    'Describe a dream place in detail.',
    'Have you ever known you were dreaming?',
    'What symbols stand out in your dreams?',
    'Did a dream affect your mood today?',
    'Describe the strangest dream you can remember.',
    'What do your nightmares have in common?',
  ],
  'body': [
    'How does your body feel right now?',
    'What movement feels good to you?',
    'How have you been sleeping?',
    'What food made you feel good recently?',
    'What does your body need today?',
    'When do you feel most energetic?',
    'What is a sensory comfort for you?',
    'How do you know when you need rest?',
    'What is something kind you did for your body?',
    'Where do you hold tension?',
    'What helps after a long day?',
    'What health question do you want answered?',
  ],
  'comfort': [
    'List ten things that comfort you.',
    'Describe your ideal cozy space.',
    'What comfort food do you love?',
    'What show or book always helps?',
    'Who could you reach out to on a hard day?',
    'What textures do you find soothing?',
    'What smell feels like home?',
    'Describe a safe place, real or imagined.',
    'What does gentleness look like today?',
    'What tiny thing could make right now better?',
    'What do you want to hear right now?',
    'What is your favourite way to rest?',
  ],
  'values': [
    'What matters most to you?',
    'When did you act in line with your values?',
    'What would you stand up for?',
    'What does honesty mean to you?',
    'What kind of person do you want to be?',
    'What do you refuse to compromise on?',
    'What makes something feel fair?',
    'How do you define success?',
    'What do you want to be remembered for?',
    'What value have you grown into?',
    'What value do you share with someone you love?',
    'What would you change in the world?',
  ],
  'future': [
    'Where do you hope to be in a year?',
    'What are you excited about?',
    'Describe a day five years from now.',
    'What do you want to learn soon?',
    'What adventure do you want to have?',
    'What would future you thank you for?',
    'What fear about the future can you soften?',
    'What would you like your home to feel like?',
    'What tradition do you want to start?',
    'What does a peaceful future look like?',
    'Write a postcard from the future.',
    'What is one thing to look forward to this week?',
  ],
  'nature': [
    'Describe the sky right now.',
    'What season fits your mood?',
    'What plant or animal do you relate to?',
    'Describe a walk you enjoyed.',
    'What is your favourite kind of weather?',
    'What sound from nature calms you?',
    'Describe the light in your room.',
    'What would you plant in a garden?',
    'Where in nature do you feel most at peace?',
    'What did you notice outside today?',
    'Describe a body of water you remember.',
    'What smell reminds you of a season?',
  ],
  'fun': [
    'If you had a superpower for a day, what would it be?',
    'What is your go-to karaoke song?',
    'Describe your dream sandwich.',
    'Which fictional world would you visit?',
    'What would you name a pet dragon?',
    'What is the silliest thing you believe?',
    'Plan a perfect lazy day.',
    'If you opened a shop, what would it sell?',
    'What would your wizard name be?',
    'Rank your favourite snacks.',
    'What hobby would you try with unlimited time?',
    'Describe your ideal treehouse.',
  ],
  'hard': [
    'What is weighing on you right now?',
    'What do you need permission for?',
    'What got you through a hard time before?',
    'What is one thing you can control today?',
    'Who could you tell how you are doing?',
    'What would rest look like right now?',
    'What is something true and kind you can say to yourself?',
    'What is too heavy to carry alone?',
    'What helped even a little today?',
    'Write down what you wish someone would say.',
    'What is the smallest next step?',
    'What can wait until tomorrow?',
  ],
  'reflection': [
    'What did this week teach you?',
    'What are you proud of lately?',
    'What would you do differently?',
    'What is changing in your life?',
    'What surprised you about yourself recently?',
    'What patterns do you notice?',
    'What did you let go of?',
    'What are you holding on to?',
    'How have you grown this year?',
    'What question keeps coming back?',
    'What are you still unsure about?',
    'What does today’s entry say about you?',
  ],
};

final jxBuiltinPrompts = <JxPrompt>[
  for (final e in _promptBank.entries)
    for (var i = 0; i < e.value.length; i++)
      JxPrompt('p.${e.key}.$i', e.key, e.value[i], depth: i < 4 ? 1 : (i < 8 ? 2 : 3)),
];

// ── Reflections ──────────────────────────────────────────────────────────────

const jxReflectionKinds = <JxOption>[
  JxOption('daily', 'Daily', 'Diaria', '☀️'),
  JxOption('weekly', 'Weekly', 'Semanal', '📅'),
  JxOption('monthly', 'Monthly', 'Mensual', '🗓️'),
  JxOption('yearly', 'Yearly', 'Anual', '🎆'),
  JxOption('entry', 'On an entry', 'Sobre una entrada', '📓'),
  JxOption('dream', 'On a dream', 'Sobre un sueño', '🌙'),
  JxOption('milestone', 'Milestone', 'Hito', '🏆'),
  JxOption('shared', 'Shared (system)', 'Compartida (sistema)', '🫂'),
];

const jxReflectionQuestions = <String, List<String>>{
  'daily': ['What stood out today?', 'What do I want to carry into tomorrow?'],
  'weekly': ['What went well this week?', 'What was hard?', 'What do I want next week to feel like?'],
  'monthly': ['How did this month feel overall?', 'What changed?', 'What am I proud of?'],
  'yearly': ['What defined this year?', 'Who mattered most?', 'What am I bringing forward?'],
  'entry': ['Reading this again, what do I notice?', 'What would I tell the person who wrote it?'],
  'dream': ['What might this dream connect to?', 'How do I feel about it now?'],
  'milestone': ['What did it take to get here?', 'How do I want to mark it?'],
  'shared': ['What does everyone want to add?'],
};

// ── Dreams ───────────────────────────────────────────────────────────────────

/// 21 built-in dream classifications. The first seven ids match the earlier
/// `types` field so older dreams keep their tags.
const jxDreamClasses = <JxOption>[
  JxOption('vivid', 'Vivid', 'Vívido', '🌈'),
  JxOption('lucid', 'Lucid', 'Lúcido', '💡'),
  JxOption('nightmare', 'Nightmare', 'Pesadilla', '😱'),
  JxOption('recurring', 'Recurring', 'Recurrente', '🔁'),
  JxOption('fragment', 'Fragment', 'Fragmento', '🧩'),
  JxOption('shared', 'Shared', 'Compartido', '🫂'),
  JxOption('calm', 'Calm', 'Tranquilo', '😌'),
  JxOption('bad', 'Bad dream', 'Mal sueño', '😟'),
  JxOption('falselucid', 'False awakening', 'Falso despertar', '🛏️'),
  JxOption('prophetic', 'Felt prophetic', 'Se sintió premonitorio', '🔮'),
  JxOption('flying', 'Flying', 'Volar', '🕊️'),
  JxOption('chase', 'Being chased', 'Persecución', '🏃'),
  JxOption('memory', 'Memory-based', 'Basado en recuerdo', '🕰️'),
  JxOption('innerworld', 'Inner world', 'Mundo interior', '🏞️'),
  JxOption('headmate', 'Headmate appeared', 'Apareció un integrante', '👥'),
  JxOption('surreal', 'Surreal', 'Surrealista', '🫠'),
  JxOption('adventure', 'Adventure', 'Aventura', '🗺️'),
  JxOption('romantic', 'Romantic', 'Romántico', '💞'),
  JxOption('funny', 'Funny', 'Divertido', '😂'),
  JxOption('sleepparalysis', 'Sleep paralysis', 'Parálisis del sueño', '🫥'),
  JxOption('nap', 'Nap dream', 'Sueño de siesta', '😴'),
];

/// 13 characteristics rated on a scale (default 0–5).
const jxDreamCharacteristics = <JxOption>[
  JxOption('vividness', 'Vividness', 'Viveza', '🌈'),
  JxOption('clarity', 'Clarity', 'Claridad', '🔍'),
  JxOption('lucidity', 'Lucidity', 'Lucidez', '💡'),
  JxOption('control', 'Control', 'Control', '🎮'),
  JxOption('realism', 'Realism', 'Realismo', '🏙️'),
  JxOption('bizarreness', 'Bizarreness', 'Rareza', '🫠'),
  JxOption('intensity', 'Emotional intensity', 'Intensidad emocional', '🔥'),
  JxOption('pleasantness', 'Pleasantness', 'Agrado', '🌸'),
  JxOption('fear', 'Fear', 'Miedo', '😨'),
  JxOption('length', 'Felt length', 'Duración sentida', '⏳'),
  JxOption('coherence', 'Story coherence', 'Coherencia', '🧵'),
  JxOption('recall', 'Recall', 'Recuerdo', '🧠'),
  JxOption('impact', 'Impact on day', 'Impacto en el día', '🌅'),
];

const jxSensory = <JxOption>[
  JxOption('sight', 'Sight', 'Vista', '👁️'),
  JxOption('sound', 'Sound', 'Sonido', '👂'),
  JxOption('touch', 'Touch', 'Tacto', '✋'),
  JxOption('smell', 'Smell', 'Olfato', '👃'),
  JxOption('taste', 'Taste', 'Gusto', '👅'),
  JxOption('temperature', 'Temperature', 'Temperatura', '🌡️'),
  JxOption('pain', 'Pain', 'Dolor', '🤕'),
  JxOption('movement', 'Movement', 'Movimiento', '🌀'),
  JxOption('colour', 'Colour', 'Color', '🎨'),
];

const jxEmotionPhases = <JxOption>[
  JxOption('before', 'Before sleep', 'Antes de dormir', '🌆'),
  JxOption('during', 'During dream', 'Durante el sueño', '🌙'),
  JxOption('after', 'On waking', 'Al despertar', '🌅'),
  JxOption('later', 'Later', 'Más tarde', '☀️'),
];

const jxRecallLevels = <JxOption>[
  JxOption('none', 'Just a feeling', 'Solo una sensación', '🌫️'),
  JxOption('fragment', 'Fragments', 'Fragmentos', '🧩'),
  JxOption('partial', 'Partial', 'Parcial', '🌗'),
  JxOption('most', 'Most of it', 'Casi todo', '🌖'),
  JxOption('full', 'Full recall', 'Todo', '🌕'),
];

const jxSymbolCategories = <JxOption>[
  JxOption('object', 'Object', 'Objeto', '🗝️'),
  JxOption('animal', 'Animal', 'Animal', '🐾'),
  JxOption('nature', 'Nature', 'Naturaleza', '🌊'),
  JxOption('action', 'Action', 'Acción', '🏃'),
  JxOption('place', 'Place feature', 'Elemento de lugar', '🚪'),
  JxOption('colour', 'Colour', 'Color', '🎨'),
  JxOption('number', 'Number', 'Número', '🔢'),
  JxOption('body', 'Body', 'Cuerpo', '🫀'),
  JxOption('vehicle', 'Vehicle', 'Vehículo', '🚗'),
  JxOption('other', 'Other', 'Otro', '✳️'),
];

const jxPersonRoles = <JxOption>[
  JxOption('headmate', 'Headmate', 'Integrante', '🫂'),
  JxOption('friend', 'Friend', 'Amistad', '🧑‍🤝‍🧑'),
  JxOption('family', 'Family', 'Familia', '🏠'),
  JxOption('stranger', 'Stranger', 'Desconocido', '👤'),
  JxOption('figure', 'Public figure', 'Figura pública', '⭐'),
  JxOption('fictional', 'Fictional', 'Ficticio', '🧚'),
  JxOption('creature', 'Creature', 'Criatura', '🐉'),
  JxOption('other', 'Other', 'Otro', '✳️'),
];

const jxPlaceTypes = <JxOption>[
  JxOption('home', 'Home', 'Casa', '🏠'),
  JxOption('school', 'School', 'Escuela', '🏫'),
  JxOption('city', 'City', 'Ciudad', '🏙️'),
  JxOption('nature', 'Nature', 'Naturaleza', '🌲'),
  JxOption('water', 'Water', 'Agua', '🌊'),
  JxOption('building', 'Building', 'Edificio', '🏛️'),
  JxOption('vehicle', 'Vehicle', 'Vehículo', '🚆'),
  JxOption('innerworld', 'Inner world', 'Mundo interior', '🏞️'),
  JxOption('impossible', 'Impossible place', 'Lugar imposible', '🌀'),
  JxOption('other', 'Other', 'Otro', '✳️'),
];

const jxDreamEmotions = <JxOption>[
  JxOption('joy', 'Joy', 'Alegría', '😊'),
  JxOption('calm', 'Calm', 'Calma', '😌'),
  JxOption('love', 'Love', 'Amor', '🥰'),
  JxOption('wonder', 'Wonder', 'Asombro', '🤩'),
  JxOption('curious', 'Curious', 'Curiosidad', '🧐'),
  JxOption('confusion', 'Confused', 'Confusión', '😵‍💫'),
  JxOption('anxiety', 'Anxious', 'Ansiedad', '😰'),
  JxOption('fear', 'Fear', 'Miedo', '😨'),
  JxOption('sadness', 'Sad', 'Tristeza', '😢'),
  JxOption('anger', 'Angry', 'Enojo', '😠'),
  JxOption('shame', 'Ashamed', 'Vergüenza', '😳'),
  JxOption('lonely', 'Lonely', 'Soledad', '🥺'),
  JxOption('nostalgia', 'Nostalgic', 'Nostalgia', '🥹'),
  JxOption('excitement', 'Excited', 'Emoción', '😆'),
  JxOption('peaceful', 'Peaceful', 'Paz', '🕊️'),
  JxOption('numb', 'Numb', 'Entumecido', '😶'),
];

/// Dream-tab navigation pages.
const jxDreamPages = <JxAction>[
  JxAction('diary', 'Diary', 'Diario', Icons.auto_stories_outlined),
  JxAction('calendar', 'Calendar', 'Calendario', Icons.calendar_month_outlined),
  JxAction('patterns', 'Patterns', 'Patrones', Icons.bubble_chart_outlined),
  JxAction('recurring', 'Recurring', 'Recurrentes', Icons.repeat),
  JxAction('symbols', 'Symbols', 'Símbolos', Icons.key_outlined),
  JxAction('people', 'People', 'Personas', Icons.people_outline),
  JxAction('places', 'Places', 'Lugares', Icons.landscape_outlined),
  JxAction('themes', 'Themes', 'Temas', Icons.style_outlined),
  JxAction('collections', 'Collections', 'Colecciones', Icons.collections_bookmark_outlined),
  JxAction('atlas', 'Dream Atlas', 'Atlas de sueños', Icons.public),
  JxAction('prompts', 'Prompts', 'Consignas', Icons.lightbulb_outline),
  JxAction('insights', 'Insights', 'Patrones y datos', Icons.insights_outlined),
  JxAction('settings', 'Settings', 'Ajustes', Icons.settings_outlined),
];

/// Journal-tab navigation pages.
const jxJournalPages = <JxAction>[
  JxAction('home', 'Journal', 'Diario', Icons.home_outlined),
  JxAction('all', 'All Entries', 'Todas las entradas', Icons.list_alt),
  JxAction('calendar', 'Calendar', 'Calendario', Icons.calendar_month_outlined),
  JxAction('collections', 'Collections', 'Colecciones', Icons.folder_outlined),
  JxAction('drafts', 'Drafts', 'Borradores', Icons.edit_note),
  JxAction('favorites', 'Favorites', 'Favoritas', Icons.star_border),
  JxAction('archived', 'Archived', 'Archivadas', Icons.archive_outlined),
  JxAction('insights', 'Insights', 'Datos', Icons.insights_outlined),
  JxAction('templates', 'Templates', 'Plantillas', Icons.description_outlined),
  JxAction('deleted', 'Recently Deleted', 'Eliminadas', Icons.delete_outline),
  JxAction('io', 'Import / Export', 'Importar / Exportar', Icons.import_export),
  JxAction('settings', 'Settings', 'Ajustes', Icons.settings_outlined),
];

const jxDreamGuide = <(String, String)>[
  ('Keep it close', 'Keep your phone or a notebook near the bed and log before you get up.'),
  ('Start with a feeling', 'If nothing else comes back, write how you felt. Fragments often lead to more.'),
  ('Don’t move yet', 'Stay still for a moment after waking; movement can scatter recall.'),
  ('Name the scenes', 'Write each scene as a short title first, then fill in details.'),
  ('Order can wait', 'Mark the order as uncertain rather than forcing a sequence.'),
  ('Meaning is yours', 'Symbols mean what they mean to you. Prism never assigns meanings.'),
  ('Nightmares are allowed', 'You can log a nightmare briefly and hide details behind a content warning.'),
];
