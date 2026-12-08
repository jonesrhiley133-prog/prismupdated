import 'package:flutter/material.dart';

/// Dissociation tracker storage. Every record is a tracker record of one of
/// these kinds, so it stays local-first, goes into backups and encrypted
/// sync like the rest of Prism, and never reaches social or public surfaces.
abstract final class DxKind {
  static const entry = 'dx.entry';
  static const descriptor = 'dx.descriptor';
  static const template = 'dx.template';
  static const grounding = 'dx.grounding';
  static const feedback = 'dx.feedback';
  static const settings = 'dx.settings';

  static const all = [entry, descriptor, template, grounding, feedback, settings];
}

/// Built-in content for the Dissociation tracker. Everything here is a
/// self-reported observation, never a diagnosis. Keys are stable: entries
/// store keys plus a label snapshot, so renaming never rewrites history.

class DxCategory {
  const DxCategory(this.key, this.en, this.es, this.icon);
  final String key;
  final String en;
  final String es;
  final IconData icon;
  String label(bool es_) => es_ ? es : en;
}

const dxCategories = [
  DxCategory('dp', 'Depersonalization-related', 'Despersonalización', Icons.person_outline),
  DxCategory('dr', 'Derealization-related', 'Desrealización', Icons.landscape_outlined),
  DxCategory('cog', 'Cognitive', 'Cognitivo', Icons.psychology_outlined),
  DxCategory('emo', 'Emotional', 'Emocional', Icons.favorite_border),
  DxCategory('sen', 'Sensory', 'Sensorial', Icons.hearing_outlined),
  DxCategory('mem', 'Memory and awareness', 'Memoria y conciencia', Icons.history_toggle_off),
  DxCategory('gen', 'General', 'General', Icons.blur_on),
];

DxCategory dxCategory(String key) =>
    dxCategories.firstWhere((c) => c.key == key, orElse: () => dxCategories.last);

class DxDescriptor {
  const DxDescriptor(this.key, this.cat, this.en, this.es, {this.emoji});
  final String key;
  final String cat;
  final String en;
  final String es;
  final String? emoji;
}

const dxBuiltInDescriptors = <DxDescriptor>[
  // Depersonalization-related
  DxDescriptor('dp.self', 'dp', 'Disconnected from myself', 'Desconectado/a de mí'),
  DxDescriptor('dp.unfamiliar', 'dp', 'Unfamiliar to myself', 'Extraño/a para mí'),
  DxDescriptor('dp.emotions', 'dp', 'Detached from emotions', 'Separado/a de mis emociones'),
  DxDescriptor('dp.voice', 'dp', 'Disconnected from my voice', 'Desconectado/a de mi voz'),
  DxDescriptor('dp.observer', 'dp', 'Like an observer', 'Como un observador'),
  DxDescriptor(
    'dp.body',
    'dp',
    'Disconnected from physical sensations',
    'Desconectado/a de sensaciones físicas',
  ),
  DxDescriptor('dp.actions', 'dp', 'Distant from my actions', 'Lejos de mis acciones'),
  DxDescriptor('dp.feelings', 'dp', 'Hard to recognise my own feelings', 'Me cuesta reconocer lo que siento'),
  // Derealization-related
  DxDescriptor('dr.unfamiliar', 'dr', 'Surroundings feel unfamiliar', 'El entorno parece extraño'),
  DxDescriptor('dr.dreamlike', 'dr', 'Surroundings feel dreamlike', 'El entorno parece un sueño'),
  DxDescriptor('dr.distant', 'dr', 'Distant from the environment', 'Lejos del entorno'),
  DxDescriptor('dr.sounds', 'dr', 'Sounds feel far away', 'Los sonidos se oyen lejos'),
  DxDescriptor('dr.places', 'dr', 'Familiar places feel strange', 'Lugares conocidos parecen raros'),
  DxDescriptor('dr.foggy', 'dr', 'Visual surroundings feel foggy', 'Lo que veo parece nublado'),
  DxDescriptor('dr.present', 'dr', 'Hard to feel present', 'Me cuesta sentirme presente'),
  DxDescriptor('dr.people', 'dr', 'Disconnected from people nearby', 'Desconectado/a de quienes están cerca'),
  // Cognitive
  DxDescriptor('cog.fog', 'cog', 'Brain fog', 'Niebla mental'),
  DxDescriptor('cog.focus', 'cog', 'Hard to concentrate', 'Me cuesta concentrarme'),
  DxDescriptor('cog.thread', 'cog', 'Losing my train of thought', 'Pierdo el hilo'),
  DxDescriptor('cog.process', 'cog', 'Hard to process information', 'Me cuesta procesar información'),
  DxDescriptor('cog.conversations', 'cog', 'Hard to follow conversations', 'Me cuesta seguir conversaciones'),
  DxDescriptor('cog.confused', 'cog', 'Confusion', 'Confusión'),
  DxDescriptor('cog.words', 'cog', 'Hard to find words', 'Me cuesta encontrar palabras'),
  DxDescriptor('cog.blank', 'cog', 'Mental blankness', 'Mente en blanco'),
  DxDescriptor('cog.forget', 'cog', 'Forgetfulness', 'Olvidos'),
  DxDescriptor('cog.time', 'cog', 'Unsure how much time has passed', 'No sé cuánto tiempo ha pasado'),
  // Emotional
  DxDescriptor('emo.numb', 'emo', 'Emotional numbness', 'Entumecimiento emocional'),
  DxDescriptor('emo.distant', 'emo', 'Feeling distant', 'Me siento lejos'),
  DxDescriptor('emo.identify', 'emo', 'Hard to identify emotions', 'Me cuesta identificar emociones'),
  DxDescriptor('emo.overwhelmed', 'emo', 'Overwhelmed', 'Abrumado/a'),
  DxDescriptor('emo.anxious', 'emo', 'Anxiety', 'Ansiedad'),
  DxDescriptor('emo.fear', 'emo', 'Fear', 'Miedo'),
  DxDescriptor('emo.irritable', 'emo', 'Irritability', 'Irritabilidad'),
  DxDescriptor('emo.sad', 'emo', 'Sadness', 'Tristeza'),
  DxDescriptor('emo.calm', 'emo', 'Calm but disconnected', 'Tranquilo/a pero desconectado/a'),
  DxDescriptor('emo.mixed', 'emo', 'Mixed emotions', 'Emociones mezcladas'),
  DxDescriptor('emo.none', 'emo', 'No noticeable emotional change', 'Sin cambio emocional notable'),
  // Sensory
  DxDescriptor('sen.muffled', 'sen', 'Sounds feel muffled', 'Los sonidos se oyen apagados'),
  DxDescriptor('sen.noise', 'sen', 'Sensitive to noise', 'Sensible al ruido'),
  DxDescriptor('sen.light', 'sen', 'Sensitive to light', 'Sensible a la luz'),
  DxDescriptor(
    'sen.multi',
    'sen',
    'Hard to process several sensations',
    'Me cuesta procesar varias sensaciones',
  ),
  DxDescriptor('sen.distant', 'sen', 'Feeling physically distant', 'Me siento físicamente lejos'),
  DxDescriptor('sen.aware', 'sen', 'Unusually aware of surroundings', 'Muy atento/a al entorno'),
  DxDescriptor('sen.clarity', 'sen', 'Sensory clarity feels different', 'La claridad sensorial cambia'),
  DxDescriptor('sen.overload', 'sen', 'Sensory overload', 'Sobrecarga sensorial'),
  // Memory and awareness
  DxDescriptor('mem.recent', 'mem', 'Hard to recall recent activities', 'Me cuesta recordar lo reciente'),
  DxDescriptor('mem.events', 'mem', 'Unsure about recent events', 'Inseguro/a sobre hechos recientes'),
  DxDescriptor('mem.time', 'mem', 'Losing track of time', 'Pierdo la noción del tiempo'),
  DxDescriptor(
    'mem.conversation',
    'mem',
    'Hard to remember parts of conversations',
    'Me cuesta recordar partes de conversaciones',
  ),
  DxDescriptor('mem.aware', 'mem', 'Less aware of surroundings', 'Menos atento/a al entorno'),
  DxDescriptor('mem.uncertain', 'mem', 'Uncertain recollection', 'Recuerdo incierto'),
  DxDescriptor('mem.none', 'mem', 'No noticeable memory changes', 'Sin cambios notables de memoria'),
  // General
  DxDescriptor('gen.off', 'gen', 'Something feels off', 'Algo se siente raro'),
  DxDescriptor('gen.unsure', 'gen', 'I’m not sure', 'No estoy seguro/a'),
  DxDescriptor('gen.mixed', 'gen', 'Mixed', 'Mezclado'),
  DxDescriptor('gen.unspecified', 'gen', 'Unspecified', 'Sin especificar'),
  DxDescriptor('gen.unclassified', 'gen', 'Unclassified', 'Sin clasificar'),
];

/// Options offered first in Quick Log.
const dxQuickOptions = [
  'gen.off',
  'gen.unsure',
  'dp.self',
  'dr.dreamlike',
  'cog.fog',
  'emo.numb',
  'mem.time',
];

// ── Intensity ────────────────────────────────────────────────────────────────

class DxScale {
  const DxScale(this.key, this.en, this.es);
  final String key;
  final String en;
  final String es;
}

const dxScales = [
  DxScale('labels', 'Descriptive labels', 'Etiquetas'),
  DxScale('3', 'Three-point', 'Tres puntos'),
  DxScale('5', 'Five-point', 'Cinco puntos'),
  DxScale('10', 'Ten-point', 'Diez puntos'),
  DxScale('emoji', 'Emoji', 'Emoji'),
  DxScale('color', 'Colour', 'Color'),
  DxScale('custom', 'Custom', 'Personalizada'),
  DxScale('none', 'No intensity', 'Sin intensidad'),
];

const dxDefaultLabels = ['Barely noticeable', 'Mild', 'Moderate', 'Strong', 'Very intense'];
const dxDefaultLabelsEs = ['Apenas perceptible', 'Leve', 'Moderada', 'Fuerte', 'Muy intensa'];
const dxEmojiSteps = ['🌫️', '🌥️', '☁️', '🌧️', '⛈️'];
const dxColorSteps = [0xFFB8C4E8, 0xFF98A8DE, 0xFF7C8BD0, 0xFF6A6FC0, 0xFF5A56A8];

/// The steps of a scale. [custom] is the user's own labels.
List<String> dxScaleSteps(String scale, bool es, List<String> custom) => switch (scale) {
  '3' => ['1', '2', '3'],
  '5' => ['1', '2', '3', '4', '5'],
  '10' => [for (var i = 1; i <= 10; i++) '$i'],
  'emoji' => dxEmojiSteps,
  'color' => [for (var i = 1; i <= 5; i++) '$i'],
  'custom' => custom.isEmpty ? (es ? dxDefaultLabelsEs : dxDefaultLabels) : custom,
  'none' => const [],
  _ => es ? dxDefaultLabelsEs : dxDefaultLabels,
};

// ── Independent measures (never combined into one score) ────────────────────

class DxMeasure {
  const DxMeasure(this.key, this.en, this.es, this.lowEn, this.highEn);
  final String key;
  final String en;
  final String es;
  final String lowEn;
  final String highEn;
}

const dxMeasures = [
  DxMeasure('distress', 'Distress', 'Malestar', 'None', 'A lot'),
  DxMeasure('presence', 'Sense of presence', 'Sensación de presencia', 'Far away', 'Fully here'),
  DxMeasure('clarity', 'Mental clarity', 'Claridad mental', 'Foggy', 'Clear'),
  DxMeasure('connection', 'Emotional connection', 'Conexión emocional', 'Distant', 'Connected'),
  DxMeasure('awareness', 'Environmental awareness', 'Conciencia del entorno', 'Low', 'High'),
  DxMeasure('focus', 'Ability to concentrate', 'Capacidad de concentración', 'Hard', 'Easy'),
  DxMeasure('comfort', 'Sensory comfort', 'Comodidad sensorial', 'Uncomfortable', 'Comfortable'),
  DxMeasure('communicate', 'Ability to communicate', 'Capacidad de comunicar', 'Hard', 'Easy'),
  DxMeasure('impact', 'Impact on daily activities', 'Impacto en el día', 'None', 'A lot'),
];

// ── Context ──────────────────────────────────────────────────────────────────

class DxContext {
  const DxContext(this.key, this.en, this.es, this.icon);
  final String key;
  final String en;
  final String es;
  final IconData icon;
}

const dxContexts = [
  DxContext('school', 'School', 'Escuela', Icons.school_outlined),
  DxContext('work', 'Work', 'Trabajo', Icons.work_outline),
  DxContext('home', 'Home', 'Casa', Icons.home_outlined),
  DxContext('social', 'Social situation', 'Situación social', Icons.groups_outlined),
  DxContext('crowd', 'Crowded place', 'Lugar con gente', Icons.people_alt_outlined),
  DxContext('loud', 'Loud place', 'Lugar ruidoso', Icons.volume_up_outlined),
  DxContext('bright', 'Bright place', 'Lugar luminoso', Icons.wb_sunny_outlined),
  DxContext('routine', 'Change in routine', 'Cambio de rutina', Icons.shuffle),
  DxContext('conflict', 'Conflict', 'Conflicto', Icons.forum_outlined),
  DxContext('stress', 'Stress', 'Estrés', Icons.bolt_outlined),
  DxContext('fatigue', 'Fatigue', 'Cansancio', Icons.battery_2_bar),
  DxContext('sleep', 'Poor sleep', 'Dormí mal', Icons.bedtime_outlined),
  DxContext('discomfort', 'Physical discomfort', 'Malestar físico', Icons.accessibility_new),
  DxContext('ill', 'Illness', 'Enfermedad', Icons.sick_outlined),
  DxContext('relax', 'Relaxation', 'Relajación', Icons.self_improvement),
  DxContext('none', 'Nothing identifiable', 'Nada identificable', Icons.remove_circle_outline),
  DxContext('unknown', 'Unknown', 'Desconocido', Icons.help_outline),
];

// ── Detailed log sections and template presets ───────────────────────────────

/// Sections of the log form, in default order. Templates switch them on or off
/// and reorder them; [quickDefault] says whether they show in Quick Log.
class DxSection {
  const DxSection(this.key, this.en, this.es, this.icon, {this.quickDefault = false});
  final String key;
  final String en;
  final String es;
  final IconData icon;
  final bool quickDefault;
}

const dxSections = [
  DxSection('experience', 'Experience', 'Experiencia', Icons.blur_on, quickDefault: true),
  DxSection('intensity', 'Intensity', 'Intensidad', Icons.tune, quickDefault: true),
  DxSection('time', 'Time and duration', 'Hora y duración', Icons.schedule, quickDefault: true),
  DxSection('who', 'Who', 'Quién', Icons.diversity_3_outlined, quickDefault: true),
  DxSection('measures', 'How things feel', 'Cómo se siente', Icons.equalizer),
  DxSection('context', 'Context', 'Contexto', Icons.place_outlined),
  DxSection('notes', 'Notes', 'Notas', Icons.notes),
  DxSection('grounding', 'Grounding used', 'Anclaje usado', Icons.spa_outlined),
  DxSection('links', 'Linked records', 'Registros enlazados', Icons.link),
  DxSection('custom', 'Your questions', 'Tus preguntas', Icons.quiz_outlined),
];

class DxPreset {
  const DxPreset(
    this.key,
    this.en,
    this.es,
    this.sections, {
    this.categories = const [],
    this.measures = const [],
  });
  final String key;
  final String en;
  final String es;
  final List<String> sections;

  /// Descriptor categories to show first (empty = all).
  final List<String> categories;
  final List<String> measures;
}

const dxPresets = [
  DxPreset('minimal', 'Minimal Check-In', 'Registro mínimo', ['experience', 'intensity', 'time']),
  DxPreset(
    'general',
    'General Dissociation',
    'General',
    ['experience', 'intensity', 'time', 'who', 'measures', 'context', 'notes'],
    measures: ['distress', 'presence', 'clarity'],
  ),
  DxPreset(
    'dp',
    'Depersonalization Experiences',
    'Despersonalización',
    ['experience', 'intensity', 'time', 'measures', 'notes'],
    categories: ['dp', 'emo'],
    measures: ['presence', 'connection'],
  ),
  DxPreset(
    'dr',
    'Derealization Experiences',
    'Desrealización',
    ['experience', 'intensity', 'time', 'measures', 'context', 'notes'],
    categories: ['dr', 'sen'],
    measures: ['presence', 'awareness'],
  ),
  DxPreset(
    'cog',
    'Cognitive and Brain Fog Log',
    'Niebla mental',
    ['experience', 'intensity', 'time', 'measures', 'notes'],
    categories: ['cog'],
    measures: ['clarity', 'focus', 'communicate'],
  ),
  DxPreset(
    'emo',
    'Emotional Disconnection',
    'Desconexión emocional',
    ['experience', 'intensity', 'measures', 'links', 'notes'],
    categories: ['emo', 'dp'],
    measures: ['connection', 'distress'],
  ),
  DxPreset(
    'sen',
    'Sensory Experiences',
    'Experiencias sensoriales',
    ['experience', 'intensity', 'measures', 'context'],
    categories: ['sen', 'dr'],
    measures: ['comfort', 'awareness'],
  ),
  DxPreset(
    'mem',
    'Memory and Awareness',
    'Memoria y conciencia',
    ['experience', 'time', 'notes'],
    categories: ['mem'],
  ),
  DxPreset(
    'school',
    'School Day Check-In',
    'Día de escuela',
    ['experience', 'intensity', 'context', 'links'],
    measures: ['focus'],
  ),
  DxPreset(
    'work',
    'Workday Check-In',
    'Día de trabajo',
    ['experience', 'intensity', 'context', 'links'],
    measures: ['focus'],
  ),
  DxPreset(
    'evening',
    'Evening Reflection',
    'Reflexión de la tarde',
    ['experience', 'measures', 'notes', 'grounding'],
    measures: ['distress', 'impact'],
  ),
  DxPreset('env', 'Environmental Context', 'Contexto del entorno', ['experience', 'context', 'notes']),
  DxPreset('grounding', 'Grounding Effectiveness', 'Efecto del anclaje', [
    'experience',
    'grounding',
    'notes',
  ]),
  DxPreset('retro', 'Retrospective Entry', 'Registro retrospectivo', ['experience', 'time', 'notes']),
  DxPreset('system', 'System-Wide Check-In', 'Registro del sistema', [
    'experience',
    'who',
    'measures',
    'notes',
  ]),
  DxPreset('blank', 'Blank Custom Template', 'Plantilla en blanco', ['experience']),
];

// ── Custom field types for the Log Builder ───────────────────────────────────

const dxFieldTypes = {
  'single': ('Single choice', 'Una opción'),
  'multi': ('Multiple choice', 'Varias opciones'),
  'slider': ('Slider', 'Deslizador'),
  'rating': ('Rating', 'Valoración'),
  'check': ('Checkbox', 'Casilla'),
  'text': ('Text', 'Texto'),
  'ynu': ('Yes / No / Unsure', 'Sí / No / No sé'),
  'time': ('Timestamp', 'Marca de tiempo'),
};

// ── Grounding ────────────────────────────────────────────────────────────────

class DxGroundingActivity {
  const DxGroundingActivity(this.key, this.group, this.en, this.es, this.descEn, this.icon, this.steps);
  final String key;
  final String group;
  final String en;
  final String es;
  final String descEn;
  final IconData icon;
  final List<String> steps;
}

const dxGroundingGroups = {
  'sensory': ('Sensory', 'Sensorial'),
  'body': ('Body', 'Cuerpo'),
  'mind': ('Mind', 'Mente'),
  'soothing': ('Soothing', 'Calma'),
  'people': ('People', 'Personas'),
};

const dxGroundingBuiltIns = <DxGroundingActivity>[
  DxGroundingActivity(
    'orient',
    'sensory',
    'Gentle sensory orientation',
    'Orientación sensorial suave',
    'Notice a few things around you, at your own pace.',
    Icons.visibility_outlined,
    [
      'Look around slowly. There’s no right answer.',
      'Notice a few things you can see.',
      'Notice a sound or two, near or far.',
      'Notice something you can feel, like fabric or air.',
      'Stop whenever you like.',
    ],
  ),
  DxGroundingActivity(
    'name',
    'mind',
    'Name what you see',
    'Nombra lo que ves',
    'Quietly name objects around you.',
    Icons.format_list_bulleted,
    [
      'Pick any object you can see.',
      'Say its name, out loud or in your head.',
      'Add a colour or a shape if you like.',
      'Move on to another, or stop here.',
    ],
  ),
  DxGroundingActivity(
    'contact',
    'body',
    'Notice contact',
    'Nota el contacto',
    'Feel where you meet the chair or the floor.',
    Icons.chair_outlined,
    [
      'Notice where your body touches the chair, bed or floor.',
      'Notice your feet. You can press them down gently if that feels okay.',
      'Notice the weight being held for you.',
    ],
  ),
  DxGroundingActivity(
    'familiar',
    'mind',
    'Identify familiar surroundings',
    'Reconoce lo familiar',
    'Find things that are yours or that you know.',
    Icons.home_outlined,
    [
      'Look for something you recognise.',
      'Remind yourself where you are, if you know.',
      'It’s okay if it still feels a little strange.',
    ],
  ),
  DxGroundingActivity(
    'audio',
    'soothing',
    'Comforting audio',
    'Audio reconfortante',
    'Play something familiar from your music.',
    Icons.headphones_outlined,
    ['Open your music and choose something that feels safe.', 'Listen for as long as you like.'],
  ),
  DxGroundingActivity(
    'note',
    'soothing',
    'Read a reassurance note',
    'Lee una nota tranquilizadora',
    'Read words you wrote for yourself.',
    Icons.sticky_note_2_outlined,
    ['Read your note slowly.', 'You can edit it any time in Grounding settings.'],
  ),
  DxGroundingActivity(
    'photos',
    'soothing',
    'Look at familiar photos',
    'Mira fotos familiares',
    'Pictures of people, pets or places you know.',
    Icons.photo_library_outlined,
    ['Open a photo that feels familiar.', 'Notice small details in it.'],
  ),
  DxGroundingActivity(
    'breathe',
    'body',
    'Gentle breathing',
    'Respiración suave',
    'Breathe at whatever pace is comfortable.',
    Icons.air,
    [
      'You don’t need to change your breathing.',
      'If it feels okay, let a breath out a little slower.',
      'Stop if this feels uncomfortable.',
    ],
  ),
  DxGroundingActivity(
    'draw',
    'mind',
    'Simple colouring or drawing',
    'Colorear o dibujar',
    'Doodle anything, no skill needed.',
    Icons.brush_outlined,
    ['Grab paper or open a doodle space.', 'Draw lines, shapes or colours. Anything works.'],
  ),
  DxGroundingActivity(
    'quiet',
    'sensory',
    'Find a quiet place',
    'Busca un lugar tranquilo',
    'Somewhere with less noise and light, if you can.',
    Icons.do_not_disturb_on_outlined,
    ['If you can, move somewhere quieter or dimmer.', 'Earplugs or headphones can help too.'],
  ),
  DxGroundingActivity(
    'contact_person',
    'people',
    'Contact a trusted person',
    'Contacta a alguien de confianza',
    'Reach out to someone you trust, if you want to.',
    Icons.call_outlined,
    ['Choose someone you trust.', 'You don’t have to explain everything. A hello is enough.'],
  ),
];

const dxFeedback = {
  'helped': ('Helped', 'Ayudó'),
  'little': ('Helped a little', 'Ayudó un poco'),
  'none': ('No noticeable change', 'Sin cambio notable'),
  'uncomfortable': ('Made me uncomfortable', 'Me incomodó'),
  'unsure': ('Unsure', 'No sé'),
};

// ── Overview sections ────────────────────────────────────────────────────────

const dxOverviewSections = {
  'checkin': ('Check-in', 'Registro'),
  'timer': ('Ongoing experience', 'Experiencia en curso'),
  'week': ('Seven-day timeline', 'Últimos siete días'),
  'recent': ('Recent entries', 'Entradas recientes'),
  'grounding': ('Grounding shortcuts', 'Atajos de anclaje'),
  'patterns': ('Recent patterns', 'Patrones recientes'),
  'note': ('Personal note', 'Nota personal'),
};
