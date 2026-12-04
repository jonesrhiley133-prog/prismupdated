import 'dart:convert';
import 'dart:math' as math;

import 'package:collection/collection.dart';

import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/school/utils/school.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

// ───────────────────────────── Modules ─────────────────────────────

/// An optional School Life module. Turning one off hides it everywhere
/// without touching its data.
class SchoolModule {
  const SchoolModule(
    this.id,
    this.emoji,
    this.en,
    this.es,
    this.descEn,
    this.descEs,
  );
  final String id;
  final String emoji;
  final String en;
  final String es;
  final String descEn;
  final String descEs;
  String label(BuildContext c) => tr(c, en, es);
  String desc(BuildContext c) => tr(c, descEn, descEs);
}

const schoolModules = <SchoolModule>[
  SchoolModule(
    'academics',
    '📚',
    'Academics',
    'Académico',
    'Classes, grades, assignments and exams',
    'Clases, notas, tareas y exámenes',
  ),
  SchoolModule(
    'marchingBand',
    '🎺',
    'Marching Band',
    'Banda de marcha',
    'Rehearsals, performances, music, section responsibilities',
    'Ensayos, actuaciones, música y responsabilidades de sección',
  ),
  SchoolModule(
    'concertBand',
    '🎷',
    'Concert Band',
    'Banda de concierto',
    'Repertoire, auditions and concerts',
    'Repertorio, audiciones y conciertos',
  ),
  SchoolModule(
    'sports',
    '🏅',
    'Sports',
    'Deportes',
    'Games, practices, team schedules and personal goals',
    'Partidos, entrenamientos, horarios y metas personales',
  ),
  SchoolModule(
    'clubs',
    '🧩',
    'Clubs',
    'Clubes',
    'Meetings, memberships and responsibilities',
    'Reuniones, membresías y responsabilidades',
  ),
  SchoolModule(
    'studentGov',
    '🏛️',
    'Student Government',
    'Gobierno estudiantil',
    'Officer duties, meetings and initiatives',
    'Cargos, reuniones e iniciativas',
  ),
  SchoolModule(
    'career',
    '🛠️',
    'Career Programs',
    'Programas profesionales',
    'Projects, certifications and career preparation',
    'Proyectos, certificaciones y preparación profesional',
  ),
  SchoolModule(
    'theatre',
    '🎭',
    'Theatre',
    'Teatro',
    'Rehearsals, scripts, roles and performances',
    'Ensayos, guiones, papeles y funciones',
  ),
  SchoolModule(
    'choir',
    '🎤',
    'Choir',
    'Coro',
    'Repertoire, rehearsals and concerts',
    'Repertorio, ensayos y conciertos',
  ),
  SchoolModule(
    'volunteering',
    '🤝',
    'Volunteering',
    'Voluntariado',
    'Service hours, organizations and events',
    'Horas de servicio, organizaciones y eventos',
  ),
  SchoolModule(
    'arts',
    '🎨',
    'Art & Creative Programs',
    'Arte y programas creativos',
    'Portfolios, projects and exhibitions',
    'Portafolios, proyectos y exposiciones',
  ),
  SchoolModule(
    'custom',
    '✨',
    'Custom Activities',
    'Actividades personalizadas',
    'User-defined trackers, fields and schedules',
    'Campos, registros y horarios a tu medida',
  ),
];

SchoolModule? schoolModule(String id) =>
    schoolModules.firstWhereOrNull((m) => m.id == id);

// ─────────────────────────── Activity templates ───────────────────────────

/// A labelled field on an activity profile.
class ActField {
  const ActField(this.key, this.en, this.es);
  final String key;
  final String en;
  final String es;
  String label(BuildContext c) => tr(c, en, es);
}

/// A kind of logged session for an activity (rehearsal, game, …).
class ActLogType {
  const ActLogType(this.key, this.emoji, this.en, this.es);
  final String key;
  final String emoji;
  final String en;
  final String es;
  String label(BuildContext c) => tr(c, en, es);
}

/// How a list section on an activity profile behaves.
enum ActListStyle {
  /// Tick-off items.
  checklist,

  /// Items with a 0–100 % progress (memorisation, skill level).
  progress,

  /// Items with photos and an optional link.
  media,

  /// Plain notes / entries with optional date.
  text,
}

class ActSection {
  const ActSection(this.type, this.emoji, this.en, this.es, this.style);
  final String type;
  final String emoji;
  final String en;
  final String es;
  final ActListStyle style;
  String label(BuildContext c) => tr(c, en, es);
}

/// What a template counts in its profile header.
enum ActStat { none, attendance, record, hours, memorized }

class ActivityTemplate {
  const ActivityTemplate({
    required this.id,
    required this.module,
    required this.emoji,
    required this.en,
    required this.es,
    required this.descEn,
    required this.descEs,
    this.fields = const [],
    this.logTypes = const [],
    this.sections = const [],
    this.stats = const [ActStat.attendance],
  });
  final String id;
  final String module;
  final String emoji;
  final String en;
  final String es;
  final String descEn;
  final String descEs;
  final List<ActField> fields;
  final List<ActLogType> logTypes;
  final List<ActSection> sections;
  final List<ActStat> stats;
  String label(BuildContext c) => tr(c, en, es);
  String desc(BuildContext c) => tr(c, descEn, descEs);
}

const _goals = ActSection(
  'goal',
  '🎯',
  'Goals',
  'Metas',
  ActListStyle.progress,
);
const _duties = ActSection(
  'duty',
  '📋',
  'Responsibilities',
  'Responsabilidades',
  ActListStyle.checklist,
);
const _files = ActSection(
  'file',
  '📎',
  'Files',
  'Archivos',
  ActListStyle.media,
);
const _equipment = ActSection(
  'equipment',
  '🧰',
  'Equipment',
  'Equipo',
  ActListStyle.checklist,
);
const _announce = ActSection(
  'announcement',
  '📣',
  'Announcements',
  'Anuncios',
  ActListStyle.text,
);
const _awards = ActSection(
  'award',
  '🏆',
  'Awards & achievements',
  'Premios y logros',
  ActListStyle.text,
);
const _music = ActSection(
  'music',
  '🎼',
  'Music library',
  'Biblioteca musical',
  ActListStyle.progress,
);

const _rehearsal = ActLogType('rehearsal', '🎶', 'Rehearsal', 'Ensayo');
const _practice = ActLogType('practice', '🔁', 'Practice', 'Práctica');
const _performance = ActLogType(
  'performance',
  '🌟',
  'Performance',
  'Actuación',
);
const _meeting = ActLogType('meeting', '🗓️', 'Meeting', 'Reunión');
const _event = ActLogType('event', '📍', 'Event', 'Evento');
const _competition = ActLogType(
  'competition',
  '🏁',
  'Competition',
  'Competición',
);
const _concert = ActLogType('concert', '🎻', 'Concert', 'Concierto');

const activityTemplates = <ActivityTemplate>[
  ActivityTemplate(
    id: 'marchingBand',
    module: 'marchingBand',
    emoji: '🎺',
    en: 'Marching Band',
    es: 'Banda de marcha',
    descEn:
        'Instrument, section, repertoire, rehearsals, performances and leadership duties',
    descEs:
        'Instrumento, sección, repertorio, ensayos, actuaciones y liderazgo',
    fields: [
      ActField('band', 'Band name', 'Nombre de la banda'),
      ActField('director', 'Director', 'Director/a'),
      ActField('instrument', 'Instrument', 'Instrumento'),
      ActField('section', 'Section', 'Sección'),
      ActField('rank', 'Rank / role', 'Rango / cargo'),
    ],
    logTypes: [
      _rehearsal,
      ActLogType('sectional', '👥', 'Sectional', 'Seccional'),
      _practice,
      ActLogType('parade', '🎉', 'Parade', 'Desfile'),
      ActLogType('game', '🏈', 'Football game', 'Partido'),
      _competition,
      _concert,
    ],
    sections: [
      _music,
      ActSection(
        'leadership',
        '🧭',
        'Leadership',
        'Liderazgo',
        ActListStyle.checklist,
      ),
      ActSection(
        'equipment',
        '🧰',
        'Equipment (instruments, reeds, uniforms)',
        'Equipo (instrumentos, cañas, uniformes)',
        ActListStyle.checklist,
      ),
      ActSection(
        'season',
        '🗺️',
        'Season planner',
        'Plan de temporada',
        ActListStyle.text,
      ),
      _goals,
      _files,
    ],
    stats: [ActStat.attendance, ActStat.memorized],
  ),
  ActivityTemplate(
    id: 'concertBand',
    module: 'concertBand',
    emoji: '🎷',
    en: 'Concert Band',
    es: 'Banda de concierto',
    descEn: 'Instrument, chair, repertoire, auditions and concerts',
    descEs: 'Instrumento, atril, repertorio, audiciones y conciertos',
    fields: [
      ActField('band', 'Ensemble', 'Agrupación'),
      ActField('director', 'Director', 'Director/a'),
      ActField('instrument', 'Instrument', 'Instrumento'),
      ActField('chair', 'Chair', 'Atril'),
    ],
    logTypes: [
      _rehearsal,
      _practice,
      ActLogType('audition', '🎙️', 'Audition', 'Audición'),
      _concert,
    ],
    sections: [
      ActSection(
        'music',
        '🎼',
        'Repertoire',
        'Repertorio',
        ActListStyle.progress,
      ),
      _equipment,
      _goals,
      _files,
    ],
    stats: [ActStat.attendance, ActStat.memorized],
  ),
  ActivityTemplate(
    id: 'sports',
    module: 'sports',
    emoji: '🏅',
    en: 'Sports & Athletics',
    es: 'Deportes y atletismo',
    descEn: 'Team, position, practices, games, results and recovery notes',
    descEs:
        'Equipo, posición, entrenamientos, partidos, resultados y recuperación',
    fields: [
      ActField('sport', 'Sport', 'Deporte'),
      ActField('team', 'Team', 'Equipo'),
      ActField('position', 'Position / event', 'Posición / prueba'),
      ActField('jersey', 'Jersey number', 'Número de camiseta'),
      ActField('level', 'Level', 'Nivel'),
      ActField('coach', 'Coach', 'Entrenador/a'),
      ActField('coachContact', 'Coach contact', 'Contacto del entrenador'),
    ],
    logTypes: [
      ActLogType('practice', '🏃', 'Practice', 'Entrenamiento'),
      ActLogType('game', '🏟️', 'Game / meet', 'Partido / encuentro'),
      ActLogType('recovery', '🧊', 'Rest & recovery', 'Descanso'),
      ActLogType('training', '💪', 'Personal training', 'Entreno personal'),
    ],
    sections: [
      ActSection('roster', '👥', 'Roster', 'Plantilla', ActListStyle.text),
      ActSection(
        'skill',
        '📈',
        'Skill development',
        'Desarrollo de habilidades',
        ActListStyle.progress,
      ),
      ActSection(
        'equipment',
        '🎒',
        'Equipment checklist',
        'Lista de equipo',
        ActListStyle.checklist,
      ),
      _announce,
      _awards,
      _goals,
    ],
    stats: [ActStat.record, ActStat.attendance],
  ),
  ActivityTemplate(
    id: 'clubs',
    module: 'clubs',
    emoji: '🧩',
    en: 'Student Organizations',
    es: 'Organizaciones estudiantiles',
    descEn: 'Membership, meetings, officer duties and projects',
    descEs: 'Membresía, reuniones, cargos y proyectos',
    fields: [
      ActField('role', 'Membership / role', 'Membresía / cargo'),
      ActField('advisor', 'Advisor', 'Asesor/a'),
      ActField('meets', 'Usually meets', 'Se reúne'),
    ],
    logTypes: [
      _meeting,
      _event,
      ActLogType('project', '🛠️', 'Project work', 'Proyecto'),
    ],
    sections: [
      _duties,
      ActSection(
        'project',
        '🗂️',
        'Projects',
        'Proyectos',
        ActListStyle.progress,
      ),
      _announce,
      _goals,
      _files,
    ],
  ),
  ActivityTemplate(
    id: 'studentGov',
    module: 'studentGov',
    emoji: '🏛️',
    en: 'Student Government',
    es: 'Gobierno estudiantil',
    descEn: 'Office, meetings, officer duties and initiatives',
    descEs: 'Cargo, reuniones, responsabilidades e iniciativas',
    fields: [
      ActField('office', 'Office', 'Cargo'),
      ActField('term', 'Term', 'Mandato'),
      ActField('advisor', 'Advisor', 'Asesor/a'),
    ],
    logTypes: [_meeting, _event, ActLogType('vote', '🗳️', 'Vote', 'Votación')],
    sections: [
      ActSection(
        'duty',
        '📋',
        'Officer duties',
        'Responsabilidades del cargo',
        ActListStyle.checklist,
      ),
      ActSection(
        'initiative',
        '💡',
        'Initiatives',
        'Iniciativas',
        ActListStyle.progress,
      ),
      _announce,
      _goals,
      _files,
    ],
  ),
  ActivityTemplate(
    id: 'career',
    module: 'career',
    emoji: '🛠️',
    en: 'Career & Technical Education',
    es: 'Formación profesional',
    descEn: 'Certifications, projects, competitions and career milestones',
    descEs: 'Certificaciones, proyectos, competiciones e hitos',
    fields: [
      ActField('program', 'Program', 'Programa'),
      ActField('pathway', 'Pathway', 'Itinerario'),
      ActField('instructor', 'Instructor', 'Instructor/a'),
    ],
    logTypes: [
      ActLogType('lab', '🔧', 'Lab / shop time', 'Taller'),
      _competition,
      ActLogType('shadow', '👀', 'Job shadow', 'Observación laboral'),
      _meeting,
    ],
    sections: [
      ActSection(
        'cert',
        '📜',
        'Certifications',
        'Certificaciones',
        ActListStyle.checklist,
      ),
      ActSection(
        'project',
        '🗂️',
        'Projects',
        'Proyectos',
        ActListStyle.progress,
      ),
      ActSection(
        'milestone',
        '🚩',
        'Career milestones',
        'Hitos profesionales',
        ActListStyle.checklist,
      ),
      _awards,
      _files,
    ],
  ),
  ActivityTemplate(
    id: 'theatre',
    module: 'theatre',
    emoji: '🎭',
    en: 'Theatre & Performing Arts',
    es: 'Teatro y artes escénicas',
    descEn: 'Roles, scripts, rehearsals, costumes and performances',
    descEs: 'Papeles, guiones, ensayos, vestuario y funciones',
    fields: [
      ActField('production', 'Production', 'Producción'),
      ActField('role', 'Role', 'Papel'),
      ActField('director', 'Director', 'Director/a'),
    ],
    logTypes: [
      _rehearsal,
      ActLogType('tech', '💡', 'Tech rehearsal', 'Ensayo técnico'),
      _performance,
      ActLogType('audition', '🎙️', 'Audition', 'Audición'),
    ],
    sections: [
      ActSection(
        'line',
        '📖',
        'Scripts & lines',
        'Guiones y texto',
        ActListStyle.progress,
      ),
      ActSection(
        'costume',
        '👗',
        'Costumes & props',
        'Vestuario y utilería',
        ActListStyle.checklist,
      ),
      _duties,
      _files,
    ],
    stats: [ActStat.attendance, ActStat.memorized],
  ),
  ActivityTemplate(
    id: 'choir',
    module: 'choir',
    emoji: '🎤',
    en: 'Choir',
    es: 'Coro',
    descEn: 'Voice part, repertoire, rehearsals and concerts',
    descEs: 'Cuerda, repertorio, ensayos y conciertos',
    fields: [
      ActField('ensemble', 'Ensemble', 'Agrupación'),
      ActField('voice', 'Voice part', 'Cuerda'),
      ActField('director', 'Director', 'Director/a'),
    ],
    logTypes: [_rehearsal, _practice, _concert],
    sections: [
      ActSection(
        'music',
        '🎼',
        'Repertoire',
        'Repertorio',
        ActListStyle.progress,
      ),
      _goals,
      _files,
    ],
    stats: [ActStat.attendance, ActStat.memorized],
  ),
  ActivityTemplate(
    id: 'volunteering',
    module: 'volunteering',
    emoji: '🤝',
    en: 'Community Service',
    es: 'Servicio comunitario',
    descEn: 'Service hours, organizations, events and responsibilities',
    descEs: 'Horas de servicio, organizaciones, eventos y responsabilidades',
    fields: [
      ActField('org', 'Organization', 'Organización'),
      ActField('supervisor', 'Supervisor', 'Supervisor/a'),
      ActField('hoursGoal', 'Hours goal', 'Meta de horas'),
    ],
    logTypes: [
      ActLogType('service', '🤲', 'Service', 'Servicio'),
      _event,
      _meeting,
    ],
    sections: [
      ActSection(
        'org',
        '🏢',
        'Organizations',
        'Organizaciones',
        ActListStyle.text,
      ),
      _duties,
      _files,
    ],
    stats: [ActStat.hours],
  ),
  ActivityTemplate(
    id: 'arts',
    module: 'arts',
    emoji: '🎨',
    en: 'Creative Arts',
    es: 'Artes creativas',
    descEn: 'Projects, portfolios, exhibitions and materials',
    descEs: 'Proyectos, portafolio, exposiciones y materiales',
    fields: [
      ActField('medium', 'Medium', 'Técnica'),
      ActField('teacher', 'Teacher / mentor', 'Profesor/a / mentor'),
    ],
    logTypes: [
      ActLogType('studio', '🖌️', 'Studio time', 'Tiempo de taller'),
      ActLogType('exhibition', '🖼️', 'Exhibition', 'Exposición'),
      _meeting,
    ],
    sections: [
      ActSection('piece', '🖼️', 'Portfolio', 'Portafolio', ActListStyle.media),
      ActSection(
        'project',
        '🗂️',
        'Projects',
        'Proyectos',
        ActListStyle.progress,
      ),
      ActSection(
        'material',
        '🧴',
        'Materials',
        'Materiales',
        ActListStyle.checklist,
      ),
      _goals,
    ],
  ),
  ActivityTemplate(
    id: 'custom',
    module: 'custom',
    emoji: '✨',
    en: 'Custom Activity',
    es: 'Actividad personalizada',
    descEn: 'Custom fields, categories, schedules and tracking options',
    descEs: 'Campos, categorías, horarios y registros a tu medida',
    logTypes: [_meeting, _practice, _event],
    sections: [_duties, _goals, _files],
  ),
];

ActivityTemplate templateFor(String? id) =>
    activityTemplates.firstWhereOrNull((t) => t.id == id) ??
    activityTemplates.last;

/// Sports a Sports & Athletics activity can be set to.
const schoolSports = <(String, String, String, String)>[
  ('football', '🏈', 'Football', 'Fútbol americano'),
  ('basketball', '🏀', 'Basketball', 'Baloncesto'),
  ('volleyball', '🏐', 'Volleyball', 'Voleibol'),
  ('baseball', '⚾', 'Baseball', 'Béisbol'),
  ('softball', '🥎', 'Softball', 'Sóftbol'),
  ('track', '🏃', 'Track and field', 'Atletismo'),
  ('swimming', '🏊', 'Swimming', 'Natación'),
  ('soccer', '⚽', 'Soccer', 'Fútbol'),
  ('tennis', '🎾', 'Tennis', 'Tenis'),
  ('cheer', '📣', 'Cheerleading', 'Animación'),
  ('dance', '💃', 'Dance', 'Danza'),
  ('golf', '⛳', 'Golf', 'Golf'),
  ('badminton', '🏸', 'Badminton', 'Bádminton'),
  ('custom', '🏅', 'Custom sport', 'Otro deporte'),
];

/// Extra profile fields per sport, on top of the Sports template's.
const sportFields = <String, List<ActField>>{
  'track': [ActField('pr', 'Personal records', 'Marcas personales')],
  'swimming': [
    ActField('stroke', 'Strokes', 'Estilos'),
    ActField('pr', 'Best times', 'Mejores tiempos'),
  ],
  'golf': [ActField('handicap', 'Handicap', 'Hándicap')],
  'tennis': [ActField('ranking', 'Ladder / ranking', 'Ranking')],
  'cheer': [ActField('stunt', 'Stunt group', 'Grupo de acrobacias')],
  'dance': [ActField('style', 'Styles', 'Estilos')],
};

/// Shared log types every activity has.
const commonLogTypes = <ActLogType>[
  ActLogType('note', '📝', 'Journal note', 'Nota de diario'),
];

// ───────────────────────────── Assignment statuses ─────────────────────────

class StatusDef {
  const StatusDef(this.id, this.en, this.es, this.color, {this.done = false});
  final String id;
  final String en;
  final String es;
  final int color;

  /// Whether this status counts as finished (hidden from "due").
  final bool done;
  String label(BuildContext c) => tr(c, en, es);
  Map<String, Object?> toJson() => {
    'id': id,
    'name': en,
    'color': color,
    if (done) 'done': true,
  };
  static StatusDef? fromJson(Object? j) {
    if (j is! Map || j['id'] is! String || j['name'] is! String) return null;
    return StatusDef(
      j['id'] as String,
      j['name'] as String,
      j['name'] as String,
      j['color'] is int ? j['color'] as int : 0xFF8E7CC3,
      done: j['done'] == true,
    );
  }
}

/// Built-in statuses. `todo`, `doing` and `done` keep the ids older
/// versions stored.
const builtinStatuses = <StatusDef>[
  StatusDef('todo', 'Not started', 'Sin empezar', 0xFF8A8FA8),
  StatusDef('doing', 'In progress', 'En curso', 0xFF6C8EBF),
  StatusDef('review', 'Needs review', 'Por revisar', 0xFFE6A23C),
  StatusDef('done', 'Completed', 'Completada', 0xFF59A14F, done: true),
  StatusDef('submitted', 'Submitted', 'Entregada', 0xFF4FA3A5, done: true),
  StatusDef('graded', 'Graded', 'Calificada', 0xFF8E7CC3, done: true),
  StatusDef('missing', 'Missing', 'Falta', 0xFFE15759),
];

/// Assignment types. The first nine are the ones older versions used.
const schoolAssignmentTypes = <(String, String, String, String)>[
  ('homework', '📝', 'Homework', 'Deberes'),
  ('reading', '📖', 'Reading', 'Lectura'),
  ('essay', '✍️', 'Essay', 'Ensayo'),
  ('project', '🗂️', 'Project', 'Proyecto'),
  ('lab', '🧪', 'Lab', 'Laboratorio'),
  ('quiz', '❓', 'Quiz', 'Cuestionario'),
  ('exam', '📄', 'Exam', 'Examen'),
  ('presentation', '🎤', 'Presentation', 'Presentación'),
  ('test', '🧾', 'Test', 'Prueba'),
  ('permission', '✍🏽', 'Permission slip', 'Autorización'),
  ('form', '📋', 'Form / paperwork', 'Formulario'),
  ('other', '📌', 'Other', 'Otro'),
];

// ───────────────────────────── Settings ─────────────────────────────

/// Home sections in their default order.
const schoolSectionIds = <String>[
  'profile',
  'week',
  'actions',
  'agenda',
  'info',
  'deadlines',
  'study',
  'activities',
  'reminders',
  'goals',
  'progress',
  'fronting',
];

String schoolSectionLabel(BuildContext c, String id) => switch (id) {
  'profile' => tr(c, 'School profile', 'Perfil escolar'),
  'week' => tr(c, 'This week', 'Esta semana'),
  'actions' => tr(c, 'Quick actions', 'Acciones rápidas'),
  'agenda' => tr(c, 'Today’s agenda', 'Agenda de hoy'),
  'info' => tr(c, 'Quick info', 'Datos rápidos'),
  'deadlines' => tr(c, 'Upcoming deadlines', 'Próximas entregas'),
  'study' => tr(c, 'Study tools', 'Herramientas de estudio'),
  'activities' => tr(c, 'My activities', 'Mis actividades'),
  'reminders' => tr(c, 'School reminders', 'Avisos escolares'),
  'goals' => tr(c, 'Goals & plans', 'Metas y planes'),
  'progress' => tr(c, 'Academic progress', 'Progreso académico'),
  'fronting' => tr(c, 'Who was at school', 'Quién estuvo en clase'),
  _ => id,
};

enum SchoolDensity { compact, comfortable, detailed }

/// Words a person can rename (e.g. "Course" instead of "Class").
const schoolTermKeys = <(String, String, String)>[
  ('class', 'Class', 'Clase'),
  ('classes', 'Classes', 'Clases'),
  ('assignment', 'Assignment', 'Tarea'),
  ('assignments', 'Assignments', 'Tareas'),
  ('semester', 'Semester', 'Semestre'),
  ('teacher', 'Teacher', 'Profesor/a'),
  ('activities', 'Activities', 'Actividades'),
  ('grade', 'Grade level', 'Curso'),
];

/// Per-headmate School preferences. Only applied when "Follow who's
/// fronting" is on.
class HeadmateSchoolPrefs {
  const HeadmateSchoolPrefs({
    this.density,
    this.hiddenSections = const [],
    this.focusMinutes,
    this.breakMinutes,
    this.studyNotes,
  });
  final SchoolDensity? density;
  final List<String> hiddenSections;
  final int? focusMinutes;
  final int? breakMinutes;
  final String? studyNotes;

  Map<String, Object?> toJson() => {
    if (density != null) 'density': density!.name,
    if (hiddenSections.isNotEmpty) 'hidden': hiddenSections,
    'focus': ?focusMinutes,
    'break': ?breakMinutes,
    if (studyNotes != null && studyNotes!.isNotEmpty) 'notes': studyNotes,
  };

  static HeadmateSchoolPrefs fromJson(Object? j) {
    if (j is! Map) return const HeadmateSchoolPrefs();
    return HeadmateSchoolPrefs(
      density: SchoolDensity.values.firstWhereOrNull(
        (d) => d.name == j['density'],
      ),
      hiddenSections: _strs(j['hidden']),
      focusMinutes: j['focus'] is int ? j['focus'] as int : null,
      breakMinutes: j['break'] is int ? j['break'] as int : null,
      studyNotes: j['notes'] is String ? j['notes'] as String : null,
    );
  }
}

/// One grading-scale band.
class GradeBand {
  const GradeBand(this.letter, this.min, this.points);
  final String letter;
  final double min;
  final double points;
  Map<String, Object?> toJson() => {'l': letter, 'min': min, 'p': points};
  static GradeBand? fromJson(Object? j) {
    if (j is! Map || j['l'] is! String) return null;
    final m = j['min'], p = j['p'];
    if (m is! num || p is! num) return null;
    return GradeBand(j['l'] as String, m.toDouble(), p.toDouble());
  }
}

const defaultGradeScale = <GradeBand>[
  GradeBand('A', 93, 4.0),
  GradeBand('A−', 90, 3.7),
  GradeBand('B+', 87, 3.3),
  GradeBand('B', 83, 3.0),
  GradeBand('B−', 80, 2.7),
  GradeBand('C+', 77, 2.3),
  GradeBand('C', 73, 2.0),
  GradeBand('C−', 70, 1.7),
  GradeBand('D+', 67, 1.3),
  GradeBand('D', 60, 1.0),
  GradeBand('F', 0, 0.0),
];

List<String> _strs(Object? v) => v is List
    ? [
        for (final x in v)
          if (x is String) x,
      ]
    : const [];

/// Synced School Life settings (one record).
class SchoolSettings {
  const SchoolSettings({
    this.record,
    this.modules = const {'academics'},
    this.order = schoolSectionIds,
    this.hidden = const {},
    this.collapsed = const {},
    this.density = SchoolDensity.comfortable,
    this.terms = const {},
    this.customStatuses = const [],
    this.customTypes = const [],
    this.gradeScale = defaultGradeScale,
    this.honorsBonus = 0.5,
    this.apBonus = 1.0,
    this.creditsRequired,
    this.activeProfile,
    this.defaultProfile,
    this.associateFronting = true,
    this.followFronter = false,
    this.headmates = const {},
    this.homeItems = const {'agenda', 'deadlines'},
    this.remindAssignments = true,
    this.remindHour = 18,
    this.remindClassesMin,
    this.remindActivitiesMin = 30,
    this.lunchStart,
    this.lunchEnd,
    this.counselor,
    this.counselorContact,
    this.comfortNotes,
    this.sensory = const [],
    this.pomodoroWork = 25,
    this.pomodoroBreak = 5,
    this.pomodoroLong = 15,
    this.pomodoroEvery = 4,
  });

  final TrackerRecord? record;
  final Set<String> modules;
  final List<String> order;
  final Set<String> hidden;
  final Set<String> collapsed;
  final SchoolDensity density;
  final Map<String, String> terms;
  final List<StatusDef> customStatuses;
  final List<String> customTypes;
  final List<GradeBand> gradeScale;
  final double honorsBonus;
  final double apBonus;
  final double? creditsRequired;
  final String? activeProfile;
  final String? defaultProfile;
  final bool associateFronting;
  final bool followFronter;
  final Map<String, HeadmateSchoolPrefs> headmates;
  final Set<String> homeItems;
  final bool remindAssignments;
  final int remindHour;
  final int? remindClassesMin;
  final int? remindActivitiesMin;
  final int? lunchStart;
  final int? lunchEnd;
  final String? counselor;
  final String? counselorContact;
  final String? comfortNotes;
  final List<String> sensory;
  final int pomodoroWork;
  final int pomodoroBreak;
  final int pomodoroLong;
  final int pomodoroEvery;

  bool moduleOn(String id) => modules.contains(id);

  List<StatusDef> get statuses => [...builtinStatuses, ...customStatuses];

  StatusDef status(String id) =>
      statuses.firstWhereOrNull((s) => s.id == id) ?? builtinStatuses.first;

  /// Home sections in order, including any added after the order was saved.
  List<String> get sections => [
    for (final s in order)
      if (schoolSectionIds.contains(s)) s,
    for (final s in schoolSectionIds)
      if (!order.contains(s)) s,
  ];

  String term(BuildContext c, String key) {
    final custom = terms[key];
    if (custom != null && custom.trim().isNotEmpty) return custom.trim();
    final d = schoolTermKeys.firstWhereOrNull((t) => t.$1 == key);
    return d == null ? key : tr(c, d.$2, d.$3);
  }

  String letter(double pct) {
    for (final b in gradeScale) {
      if (pct >= b.min) return b.letter;
    }
    return gradeScale.isEmpty ? letterGrade(pct) : gradeScale.last.letter;
  }

  double points(double pct) {
    for (final b in gradeScale) {
      if (pct >= b.min) return b.points;
    }
    return gradeScale.isEmpty ? gradePoints(pct) : gradeScale.last.points;
  }

  static SchoolSettings fromRecord(TrackerRecord? r) {
    if (r == null) return const SchoolSettings();
    final f = r.fields;
    List<T> list<T>(String k, T? Function(Object?) parse) {
      final v = f[k];
      return v is List ? [for (final x in v) ?parse(x)] : <T>[];
    }

    final scale = list('scale', GradeBand.fromJson)
      ..sort((a, b) => b.min.compareTo(a.min));
    final hm = <String, HeadmateSchoolPrefs>{};
    final rawHm = f['headmates'];
    if (rawHm is Map) {
      rawHm.forEach((k, v) {
        if (k is String) hm[k] = HeadmateSchoolPrefs.fromJson(v);
      });
    }
    final terms = <String, String>{};
    final rawTerms = f['terms'];
    if (rawTerms is Map) {
      rawTerms.forEach((k, v) {
        if (k is String && v is String) terms[k] = v;
      });
    }
    int? i(String k) => f[k] is int ? f[k] as int : null;
    double? d(String k) => f[k] is num ? (f[k] as num).toDouble() : null;
    String? s(String k) =>
        f[k] is String && (f[k] as String).isNotEmpty ? f[k] as String : null;
    return SchoolSettings(
      record: r,
      modules: f['modules'] is List
          ? _strs(f['modules']).toSet()
          : {'academics'},
      order: f['order'] is List ? _strs(f['order']) : schoolSectionIds,
      hidden: _strs(f['hidden']).toSet(),
      collapsed: _strs(f['collapsed']).toSet(),
      density:
          SchoolDensity.values.firstWhereOrNull(
            (x) => x.name == f['density'],
          ) ??
          SchoolDensity.comfortable,
      terms: terms,
      customStatuses: list('statuses', StatusDef.fromJson),
      customTypes: _strs(f['types']),
      gradeScale: scale.isEmpty ? defaultGradeScale : scale,
      honorsBonus: d('honorsBonus') ?? 0.5,
      apBonus: d('apBonus') ?? 1.0,
      creditsRequired: d('creditsRequired'),
      activeProfile: s('activeProfile'),
      defaultProfile: s('defaultProfile'),
      associateFronting: f['associateFronting'] != false,
      followFronter: f['followFronter'] == true,
      headmates: hm,
      homeItems: f['homeItems'] is List
          ? _strs(f['homeItems']).toSet()
          : const {'agenda', 'deadlines'},
      remindAssignments: f['remindAssignments'] != false,
      remindHour: i('remindHour') ?? 18,
      remindClassesMin: i('remindClasses'),
      remindActivitiesMin: f.containsKey('remindActivities')
          ? i('remindActivities')
          : 30,
      lunchStart: i('lunchStart'),
      lunchEnd: i('lunchEnd'),
      counselor: s('counselor'),
      counselorContact: s('counselorContact'),
      comfortNotes: s('comfortNotes'),
      sensory: _strs(f['sensory']),
      pomodoroWork: i('pomoWork') ?? 25,
      pomodoroBreak: i('pomoBreak') ?? 5,
      pomodoroLong: i('pomoLong') ?? 15,
      pomodoroEvery: i('pomoEvery') ?? 4,
    );
  }

  /// The preferences of [memberId], when following the fronter.
  HeadmateSchoolPrefs? prefsFor(String? memberId) =>
      followFronter && memberId != null ? headmates[memberId] : null;
}

final schoolSettingsProvider = Provider<SchoolSettings>((ref) {
  final rs =
      ref.watch(trackerKindProvider(TrackerKind.schoolSettings)).value ??
      const <TrackerRecord>[];
  if (rs.isEmpty) return const SchoolSettings();
  // Oldest wins, so two devices creating settings converge.
  final sorted = [...rs]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  return SchoolSettings.fromRecord(sorted.first);
});

// ───────────────────────────── Profiles ─────────────────────────────

enum ScheduleType { traditional, block, ab }

/// A school profile: one school / academic year.
class SchoolProfile {
  const SchoolProfile(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get name => record.title;
  String? get banner => record.str('banner');
  String? get mascot => record.str('mascot');
  String? get mascotImage => record.str('mascotImage');
  String? get year => record.str('year');
  String? get grade => record.str('grade');
  String? get semester => record.str('semester');
  int get color => record.integer('color') ?? 0xFF8E7CC3;
  bool get archived => record.flag('archived');
  ScheduleType get scheduleType =>
      ScheduleType.values.firstWhereOrNull(
        (t) => t.name == record.str('scheduleType'),
      ) ??
      ScheduleType.traditional;

  /// A date that was an "A" day, for alternating schedules.
  DateTime? get abAnchor => DateTime.tryParse(record.str('abAnchor') ?? '');

  /// ISO weekdays that are school days (default Monday–Friday).
  List<int> get schoolDays {
    final v = record.fields['days'];
    if (v is List && v.isNotEmpty) {
      return [
        for (final x in v)
          if (x is int && x >= 1 && x <= 7) x,
      ];
    }
    return const [1, 2, 3, 4, 5];
  }

  DateTime? get termStart => DateTime.tryParse(record.str('termStart') ?? '');
  DateTime? get termEnd => DateTime.tryParse(record.str('termEnd') ?? '');
}

final schoolProfilesProvider = Provider<List<SchoolProfile>>((ref) {
  final rs =
      ref.watch(trackerKindProvider(TrackerKind.schoolProfile)).value ??
      const <TrackerRecord>[];
  return [for (final r in rs) SchoolProfile(r)]
    ..sort((a, b) => a.record.createdAt.compareTo(b.record.createdAt));
});

/// The profile School Life shows, or null before one is made.
final activeSchoolProfileProvider = Provider<SchoolProfile?>((ref) {
  final ps = ref.watch(schoolProfilesProvider);
  if (ps.isEmpty) return null;
  final s = ref.watch(schoolSettingsProvider);
  return ps.firstWhereOrNull((p) => p.id == s.activeProfile) ??
      ps.firstWhereOrNull((p) => !p.archived) ??
      ps.first;
});

/// Id of the profile that owns records saved without one (data from before
/// profiles existed).
String? defaultProfileId(SchoolSettings s, List<SchoolProfile> ps) =>
    ps.any((p) => p.id == s.defaultProfile)
    ? s.defaultProfile
    : ps.firstOrNull?.id;

// ───────────────────────────── Data snapshot ─────────────────────────────

/// Everything School Life shows for the active profile.
class SchoolData {
  const SchoolData({
    required this.profile,
    required this.classes,
    required this.assignments,
    required this.activities,
    required this.logs,
    required this.attendance,
    required this.items,
    required this.notes,
    required this.reflections,
    required this.decks,
    required this.cards,
    required this.study,
    required this.grades,
  });

  final SchoolProfile? profile;
  final List<TrackerRecord> classes;
  final List<TrackerRecord> assignments;
  final List<TrackerRecord> activities;
  final List<TrackerRecord> logs;
  final List<TrackerRecord> attendance;
  final List<TrackerRecord> items;
  final List<TrackerRecord> notes;
  final List<TrackerRecord> reflections;
  final List<TrackerRecord> decks;
  final List<TrackerRecord> cards;
  final List<TrackerRecord> study;
  final List<TrackerRecord> grades;

  TrackerRecord? classById(String? id) =>
      id == null ? null : classes.firstWhereOrNull((c) => c.id == id);
  TrackerRecord? activityById(String? id) =>
      id == null ? null : activities.firstWhereOrNull((c) => c.id == id);

  /// Class or activity a child record belongs to.
  TrackerRecord? parentOf(TrackerRecord r) =>
      classById(r.parentId) ?? activityById(r.parentId);

  List<TrackerRecord> itemsOf(String? parent, String type) => [
    for (final i in items)
      if (i.parentId == parent && i.str('type') == type) i,
  ]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

  List<TrackerRecord> logsOf(String parent) =>
      [
        for (final l in logs)
          if (l.parentId == parent) l,
      ]..sort(
        (a, b) => (b.occurredAt ?? b.createdAt).compareTo(
          a.occurredAt ?? a.createdAt,
        ),
      );

  List<TrackerRecord> assignmentsOf(String parent) => [
    for (final a in assignments)
      if (a.parentId == parent) a,
  ];
}

/// Splits records into the active profile's. Children follow their
/// parent class or activity; top-level records carry a `profile` field
/// (none = the default profile).
SchoolData buildSchoolData({
  required Map<String, List<TrackerRecord>> byKind,
  required SchoolProfile? profile,
  required String? defaultProfile,
}) {
  List<TrackerRecord> k(String kind) => byKind[kind] ?? const [];
  bool topIn(TrackerRecord r) {
    if (profile == null) return true;
    final p = r.str('profile') ?? defaultProfile;
    return p == null || p == profile.id;
  }

  final classes =
      [
        for (final c in k(TrackerKind.schoolClass))
          if (topIn(c)) c,
      ]..sort((a, b) {
        final o = a.sortOrder.compareTo(b.sortOrder);
        return o != 0
            ? o
            : a.title.toLowerCase().compareTo(b.title.toLowerCase());
      });
  final activities = [
    for (final c in k(TrackerKind.schoolActivity))
      if (topIn(c)) c,
  ]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  final allParents = {
    for (final c in k(TrackerKind.schoolClass)) c.id,
    for (final c in k(TrackerKind.schoolActivity)) c.id,
    for (final c in k(TrackerKind.schoolDeck)) c.id,
  };
  final parents = {
    for (final c in classes) c.id,
    for (final c in activities) c.id,
  };
  bool inScope(TrackerRecord r) {
    final p = r.parentId;
    if (p != null && allParents.contains(p)) return parents.contains(p);
    return topIn(r);
  }

  List<TrackerRecord> scoped(String kind) => [
    for (final r in k(kind))
      if (inScope(r)) r,
  ];
  final decks = scoped(TrackerKind.schoolDeck);
  final deckIds = {for (final d in decks) d.id};
  return SchoolData(
    profile: profile,
    classes: classes,
    assignments: scoped(TrackerKind.schoolAssignment),
    activities: activities,
    logs: scoped(TrackerKind.schoolLog),
    attendance: scoped(TrackerKind.schoolAttendance),
    items: scoped(TrackerKind.schoolItem),
    notes: scoped(TrackerKind.schoolNote),
    reflections: scoped(TrackerKind.schoolReflection),
    decks: decks,
    cards: [
      for (final c in k(TrackerKind.schoolCard))
        if (deckIds.contains(c.parentId)) c,
    ],
    study: scoped(TrackerKind.schoolStudy),
    grades: scoped(TrackerKind.schoolGrade),
  );
}

const schoolKinds = [
  TrackerKind.schoolClass,
  TrackerKind.schoolAssignment,
  TrackerKind.schoolActivity,
  TrackerKind.schoolLog,
  TrackerKind.schoolAttendance,
  TrackerKind.schoolItem,
  TrackerKind.schoolNote,
  TrackerKind.schoolReflection,
  TrackerKind.schoolDeck,
  TrackerKind.schoolCard,
  TrackerKind.schoolStudy,
  TrackerKind.schoolGrade,
];

final schoolDataProvider = Provider<SchoolData>((ref) {
  final profile = ref.watch(activeSchoolProfileProvider);
  final settings = ref.watch(schoolSettingsProvider);
  final profiles = ref.watch(schoolProfilesProvider);
  return buildSchoolData(
    byKind: {
      for (final kind in schoolKinds)
        kind:
            ref.watch(trackerKindProvider(kind)).value ??
            const <TrackerRecord>[],
    },
    profile: profile,
    defaultProfile: defaultProfileId(settings, profiles),
  );
});

// ───────────────────────────── Schedules ─────────────────────────────

DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Holidays/breaks as day ranges.
List<(DateTime, DateTime)> holidayRanges(SchoolData d) => [
  for (final h in d.items)
    if (h.str('type') == 'holiday' && h.occurredAt != null)
      (dayOnly(h.occurredAt!), dayOnly(h.endedAt ?? h.occurredAt!)),
];

bool isHoliday(SchoolData d, DateTime day) {
  final x = dayOnly(day);
  return holidayRanges(d).any((r) => !x.isBefore(r.$1) && !x.isAfter(r.$2));
}

bool isSchoolDay(SchoolData d, DateTime day) =>
    (d.profile?.schoolDays ?? const [1, 2, 3, 4, 5]).contains(day.weekday) &&
    !isHoliday(d, day);

/// "A" or "B" on an alternating schedule, or null.
String? abLetter(SchoolData d, DateTime day) {
  final p = d.profile;
  if (p == null || p.scheduleType != ScheduleType.ab) return null;
  final anchor = p.abAnchor;
  if (anchor == null || !isSchoolDay(d, day)) return null;
  var a = dayOnly(anchor), b = dayOnly(day);
  final forward = !b.isBefore(a);
  if (!forward) (a, b) = (b, a);
  var count = 0;
  for (var x = a; x.isBefore(b); x = DateTime(x.year, x.month, x.day + 1)) {
    if (isSchoolDay(d, x)) count++;
  }
  return count.isEven ? 'A' : 'B';
}

/// A class meeting on a specific day.
typedef ClassSlot = (TrackerRecord cls, ClassMeeting meeting);

List<ClassSlot> classesOn(SchoolData d, DateTime day) {
  if (!isSchoolDay(d, day)) return const [];
  final letter = abLetter(d, day);
  return [
    for (final (c, m) in scheduleFor(d.classes, day))
      if (letter == null || c.str('abDay') == null || c.str('abDay') == letter)
        (c, m),
  ];
}

/// Weekly meetings for an activity (same shape as class schedules).
List<ClassMeeting> activitySchedule(TrackerRecord a) => classSchedule(a);

// ───────────────────────────── Agenda ─────────────────────────────

enum AgendaKind { classMeeting, activity, log, assignment, event, lunch }

class AgendaEntry {
  const AgendaEntry({
    required this.kind,
    required this.start,
    this.end,
    required this.title,
    this.subtitle,
    this.color,
    this.record,
    this.emoji,
  });
  final AgendaKind kind;
  final DateTime start;
  final DateTime? end;
  final String title;
  final String? subtitle;
  final int? color;
  final TrackerRecord? record;
  final String? emoji;
}

DateTime _at(DateTime day, int minute) =>
    DateTime(day.year, day.month, day.day).add(Duration(minutes: minute));

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Classes, activity meetings, logged sessions, deadlines, events and lunch
/// on [day], in time order.
List<AgendaEntry> agendaFor(SchoolData d, SchoolSettings s, DateTime day) {
  final out = <AgendaEntry>[];
  if (s.moduleOn('academics')) {
    for (final (c, m) in classesOn(d, day)) {
      out.add(
        AgendaEntry(
          kind: AgendaKind.classMeeting,
          start: _at(day, m.startMinute),
          end: _at(day, m.endMinute),
          title: c.title,
          subtitle: [
            ?c.str(SchoolField.room),
            ?c.str(SchoolField.teacher),
          ].join(' · '),
          color: c.integer(SchoolField.color),
          record: c,
          emoji: c.str('icon'),
        ),
      );
    }
  }
  final loggedToday = <String>{};
  for (final l in d.logs) {
    final t = l.occurredAt;
    if (t == null || !_sameDay(t, day)) continue;
    final parent = d.activityById(l.parentId);
    if (parent != null &&
        !s.moduleOn(templateFor(parent.str('template')).module)) {
      continue;
    }
    if (parent != null) loggedToday.add(parent.id);
    out.add(
      AgendaEntry(
        kind: parent == null ? AgendaKind.event : AgendaKind.log,
        start: t,
        end: l.endedAt,
        title: l.title.isNotEmpty ? l.title : (parent?.title ?? ''),
        subtitle: parent?.title,
        color: parent?.integer('color'),
        record: l,
        emoji: parent?.str('icon'),
      ),
    );
  }
  {
    for (final a in d.activities) {
      if (a.flag('archived')) continue;
      if (!s.moduleOn(templateFor(a.str('template')).module)) continue;
      if (loggedToday.contains(a.id)) continue;
      for (final m in activitySchedule(a)) {
        if (m.weekday != day.weekday) continue;
        out.add(
          AgendaEntry(
            kind: AgendaKind.activity,
            start: _at(day, m.startMinute),
            end: _at(day, m.endMinute),
            title: a.title,
            color: a.integer('color'),
            record: a,
            emoji: a.str('icon') ?? templateFor(a.str('template')).emoji,
          ),
        );
      }
    }
  }
  if (s.moduleOn('academics')) {
    for (final a in d.assignments) {
      final due = a.occurredAt;
      if (due == null ||
          !_sameDay(due, day) ||
          s.status(assignmentStatus(a)).done) {
        continue;
      }
      out.add(
        AgendaEntry(
          kind: AgendaKind.assignment,
          start: due,
          title: a.title,
          subtitle: d.parentOf(a)?.title,
          color: d.parentOf(a)?.integer(SchoolField.color),
          record: a,
        ),
      );
    }
  }
  if (s.lunchStart != null && isSchoolDay(d, day)) {
    out.add(
      AgendaEntry(
        kind: AgendaKind.lunch,
        start: _at(day, s.lunchStart!),
        end: s.lunchEnd == null ? null : _at(day, s.lunchEnd!),
        title: 'Lunch',
        emoji: '🥪',
      ),
    );
  }
  out.sort((a, b) => a.start.compareTo(b.start));
  return out;
}

/// Counts per day for the week strip dots: (classes, deadlines, activities).
(int, int, int) dayCounts(SchoolData d, SchoolSettings s, DateTime day) {
  final a = agendaFor(d, s, day);
  return (
    a.where((e) => e.kind == AgendaKind.classMeeting).length,
    a.where((e) => e.kind == AgendaKind.assignment).length,
    a
        .where(
          (e) =>
              e.kind == AgendaKind.activity ||
              e.kind == AgendaKind.log ||
              e.kind == AgendaKind.event,
        )
        .length,
  );
}

// ───────────────────────────── Assignments ─────────────────────────────

bool assignmentDone(SchoolSettings s, TrackerRecord a) =>
    s.status(assignmentStatus(a)).done;

/// Open assignments due from [now] onwards (overdue first), soonest first.
List<TrackerRecord> openAssignments(
  SchoolData d,
  SchoolSettings s, {
  Set<String>? types,
}) {
  final list = [
    for (final a in d.assignments)
      if (!assignmentDone(s, a) &&
          (types == null || types.contains(a.str(SchoolField.type))))
        a,
  ];
  list.sort((a, b) {
    final x = a.occurredAt, y = b.occurredAt;
    if (x == null && y == null) return 0;
    if (x == null) return 1;
    if (y == null) return -1;
    return x.compareTo(y);
  });
  return list;
}

class Subtask {
  const Subtask(this.text, this.done);
  final String text;
  final bool done;
  Map<String, Object?> toJson() => {'t': text, if (done) 'd': true};
  static Subtask? fromJson(Object? j) => j is Map && j['t'] is String
      ? Subtask(j['t'] as String, j['d'] == true)
      : null;
}

List<Subtask> subtasksOf(TrackerRecord r, [String key = 'subtasks']) {
  final v = r.fields[key];
  return v is List ? [for (final x in v) ?Subtask.fromJson(x)] : const [];
}

/// Group-project responsibilities: who does what.
class GroupTask {
  const GroupTask(this.who, this.task, this.done);
  final String who;
  final String task;
  final bool done;
  Map<String, Object?> toJson() => {'w': who, 't': task, if (done) 'd': true};
  static GroupTask? fromJson(Object? j) => j is Map && j['w'] is String
      ? GroupTask(j['w'] as String, (j['t'] as String?) ?? '', j['d'] == true)
      : null;
}

List<GroupTask> groupTasksOf(TrackerRecord r) {
  final v = r.fields['group'];
  return v is List ? [for (final x in v) ?GroupTask.fromJson(x)] : const [];
}

/// Next due date for a recurring assignment, or null.
DateTime? nextOccurrence(TrackerRecord a) {
  final due = a.occurredAt;
  final every = a.str('repeat');
  if (due == null || every == null) return null;
  final next = switch (every) {
    'daily' => DateTime(due.year, due.month, due.day + 1, due.hour, due.minute),
    'weekly' => DateTime(
      due.year,
      due.month,
      due.day + 7,
      due.hour,
      due.minute,
    ),
    'biweekly' => DateTime(
      due.year,
      due.month,
      due.day + 14,
      due.hour,
      due.minute,
    ),
    'monthly' => DateTime(
      due.year,
      due.month + 1,
      due.day,
      due.hour,
      due.minute,
    ),
    _ => null,
  };
  if (next == null) return null;
  final until = DateTime.tryParse(a.str('repeatUntil') ?? '');
  if (until != null && next.isAfter(until.add(const Duration(days: 1)))) {
    return null;
  }
  return next;
}

// ───────────────────────────── Grades ─────────────────────────────

class GradeCategory {
  const GradeCategory(this.name, this.weight);
  final String name;
  final double weight;
  Map<String, Object?> toJson() => {'n': name, 'w': weight};
  static GradeCategory? fromJson(Object? j) =>
      j is Map && j['n'] is String && j['w'] is num
      ? GradeCategory(j['n'] as String, (j['w'] as num).toDouble())
      : null;
}

List<GradeCategory> gradeCategories(TrackerRecord cls) {
  final v = cls.fields['categories'];
  return v is List ? [for (final x in v) ?GradeCategory.fromJson(x)] : const [];
}

/// Class percentage. With weighted categories, each category's points
/// average counts by its weight (categories with no grades yet are left
/// out); otherwise the older per-assignment weights or points apply.
/// [whatIf] supplies hypothetical scores (0–1) by assignment id.
double? classGrade(
  TrackerRecord cls,
  Iterable<TrackerRecord> assignments, {
  Map<String, double> whatIf = const {},
}) {
  double? score(TrackerRecord a) => whatIf[a.id] ?? assignmentScore(a);
  final cats = gradeCategories(cls);
  if (cats.isEmpty) {
    if (whatIf.isEmpty) return classPercent(assignments);
    // Re-express hypothetical scores as points out of 100.
    final adjusted = [
      for (final a in assignments)
        whatIf.containsKey(a.id)
            ? a.withFields({
                SchoolField.earned: whatIf[a.id]! * 100,
                SchoolField.possible: 100.0,
              })
            : a,
    ];
    return classPercent(adjusted);
  }
  var sum = 0.0, wsum = 0.0;
  for (final c in cats) {
    var earned = 0.0, possible = 0.0;
    for (final a in assignments) {
      if ((a.str('category') ?? '') != c.name) continue;
      final s = score(a);
      if (s == null) continue;
      final p = whatIf.containsKey(a.id)
          ? (a.number(SchoolField.possible) ?? 100)
          : a.number(SchoolField.possible)!;
      earned += s * p;
      possible += p;
    }
    if (possible <= 0 || c.weight <= 0) continue;
    sum += earned / possible * c.weight;
    wsum += c.weight;
  }
  if (wsum == 0) return null;
  return sum / wsum * 100;
}

/// Level bonus for a weighted GPA.
double levelBonus(SchoolSettings s, TrackerRecord cls) =>
    switch (cls.str('level')) {
      'honors' => s.honorsBonus,
      'ap' || 'ib' || 'dual' => s.apBonus,
      _ => 0,
    };

/// (unweighted, weighted) credit-weighted GPA over graded classes.
(double?, double?) gpaPair(SchoolData d, SchoolSettings s) {
  var pts = 0.0, wpts = 0.0, cr = 0.0;
  for (final c in d.classes) {
    final p = classGrade(c, d.assignmentsOf(c.id));
    if (p == null) continue;
    final credits = c.number(SchoolField.credits) ?? 1;
    final base = s.points(p);
    pts += base * credits;
    wpts += (base + (base > 0 ? levelBonus(s, c) : 0)) * credits;
    cr += credits;
  }
  if (cr == 0) return (null, null);
  return (pts / cr, wpts / cr);
}

/// (earned, in progress) credits: finished classes and archived final
/// grades count as earned; current classes as in progress.
(double, double) creditTotals(SchoolData d, {List<TrackerRecord>? allGrades}) {
  var earned = 0.0, inProgress = 0.0;
  for (final c in d.classes) {
    final cr = c.number(SchoolField.credits) ?? 0;
    if (c.flag('finished')) {
      earned += cr;
    } else {
      inProgress += cr;
    }
  }
  final finished = {
    for (final c in d.classes)
      if (c.flag('finished')) c.id,
  };
  for (final g in allGrades ?? d.grades) {
    // A finished class already counted its credits above.
    if (finished.contains(g.str('classId'))) continue;
    if (g.flag('passed') || (g.number('percent') ?? 0) >= 60) {
      earned += g.number(SchoolField.credits) ?? 0;
    }
  }
  return (earned, inProgress);
}

// ───────────────────────────── Attendance ─────────────────────────────

const attendanceStatuses = <(String, String, String, String)>[
  ('present', '✅', 'Present', 'Presente'),
  ('tardy', '⏰', 'Tardy', 'Tarde'),
  ('absent', '❌', 'Absent', 'Ausente'),
  ('excused', '📝', 'Excused', 'Justificada'),
];

class AttendanceStats {
  const AttendanceStats(this.present, this.tardy, this.absent, this.excused);
  final int present;
  final int tardy;
  final int absent;
  final int excused;
  int get total => present + tardy + absent + excused;

  /// Share of counted sessions attended (excused ones aren't counted).
  double? get rate {
    final counted = present + tardy + absent;
    return counted == 0 ? null : (present + tardy) / counted;
  }
}

AttendanceStats attendanceStats(Iterable<TrackerRecord> rs) {
  var p = 0, t = 0, a = 0, e = 0;
  for (final r in rs) {
    switch (r.str('status')) {
      case 'present':
        p++;
      case 'tardy':
        t++;
      case 'absent':
        a++;
      case 'excused':
        e++;
    }
  }
  return AttendanceStats(p, t, a, e);
}

/// Attendance on activity sessions (logs with an `attendance` field).
AttendanceStats logAttendance(Iterable<TrackerRecord> logs) => attendanceStats([
  for (final l in logs)
    if (l.str('attendance') != null)
      l.withFields({'status': l.str('attendance')}),
]);

/// Wins, losses and ties from game results.
(int, int, int) seasonRecord(Iterable<TrackerRecord> logs) {
  var w = 0, l = 0, t = 0;
  for (final g in logs) {
    switch (g.str('result')) {
      case 'win':
        w++;
      case 'loss':
        l++;
      case 'tie':
        t++;
    }
  }
  return (w, l, t);
}

double serviceHours(Iterable<TrackerRecord> logs) =>
    logs.fold(0.0, (t, l) => t + (l.number('hours') ?? 0));

/// Average progress (0–100) of progress-style items of [type].
double? averageProgress(Iterable<TrackerRecord> items) {
  final v = [for (final i in items) ?i.number('progress')];
  return v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;
}

// ───────────────────────────── Flashcards ─────────────────────────────

/// SM-2 review. [quality] 0–5 (0–2 = forgot). Returns the updated fields.
Map<String, Object?> reviewCard(TrackerRecord card, int quality, DateTime now) {
  var ease = card.number('ease') ?? 2.5;
  var reps = card.integer('reps') ?? 0;
  var interval = card.integer('interval') ?? 0;
  final q = quality.clamp(0, 5);
  if (q < 3) {
    reps = 0;
    interval = 1;
  } else {
    reps++;
    interval = switch (reps) {
      1 => 1,
      2 => 6,
      _ => (interval * ease).round(),
    };
  }
  ease = math.max(1.3, ease + 0.1 - (5 - q) * (0.08 + (5 - q) * 0.02));
  final due = dayOnly(now).add(Duration(days: interval));
  return {
    'ease': double.parse(ease.toStringAsFixed(3)),
    'reps': reps,
    'interval': interval,
    'due': due.toIso8601String(),
    'lastReview': now.toIso8601String(),
  };
}

bool cardDue(TrackerRecord card, DateTime now) {
  final due = DateTime.tryParse(card.str('due') ?? '');
  return due == null || !due.isAfter(now);
}

// ───────────────────────────── Pomodoro ─────────────────────────────

class PomodoroPhase {
  const PomodoroPhase(this.isBreak, this.remaining, this.cycle, this.isLong);
  final bool isBreak;
  final Duration remaining;

  /// 1-based focus round.
  final int cycle;
  final bool isLong;
}

/// Phase of a Pomodoro started at [start], with the given lengths.
PomodoroPhase pomodoroPhase(
  DateTime start,
  DateTime now, {
  int work = 25,
  int brk = 5,
  int long = 15,
  int every = 4,
}) {
  var t = now.difference(start).inSeconds;
  if (t < 0) t = 0;
  var cycle = 1;
  while (true) {
    final w = work * 60;
    if (t < w) {
      return PomodoroPhase(false, Duration(seconds: w - t), cycle, false);
    }
    t -= w;
    final isLong = every > 0 && cycle % every == 0;
    final b = (isLong ? long : brk) * 60;
    if (t < b) {
      return PomodoroPhase(true, Duration(seconds: b - t), cycle, isLong);
    }
    t -= b;
    cycle++;
    if (cycle > 1000) {
      return PomodoroPhase(false, Duration.zero, cycle, false);
    }
  }
}

// ───────────────────────────── Actions ─────────────────────────────

class SchoolActions {
  SchoolActions(this.ref);
  final Ref ref;
  TrackerNotifier get _n => ref.read(trackerNotifierProvider.notifier);

  /// Merges [changes] into the settings record (creating it if needed).
  Future<void> saveSettings(Map<String, Object?> changes) async {
    final s = ref.read(schoolSettingsProvider);
    final r = s.record;
    if (r == null) {
      await _n.create(
        kind: TrackerKind.schoolSettings,
        title: 'School settings',
        fields: {
          for (final e in changes.entries)
            if (e.value != null) e.key: e.value,
        },
      );
    } else {
      await _n.save(r.withFields(changes));
    }
  }

  Future<void> toggleModule(String id, bool on) {
    final s = ref.read(schoolSettingsProvider);
    final next = {...s.modules};
    on ? next.add(id) : next.remove(id);
    return saveSettings({'modules': next.toList()});
  }

  Future<void> setHeadmatePrefs(String memberId, HeadmateSchoolPrefs p) {
    final s = ref.read(schoolSettingsProvider);
    final m = {for (final e in s.headmates.entries) e.key: e.value.toJson()};
    final j = p.toJson();
    j.isEmpty ? m.remove(memberId) : m[memberId] = j;
    return saveSettings({'headmates': m.isEmpty ? null : m});
  }

  /// Creates a school profile. The first one also becomes the default
  /// owner of records made before profiles existed.
  Future<TrackerRecord> createProfile(
    String name,
    Map<String, Object?> fields,
  ) async {
    final had = ref.read(schoolProfilesProvider).isNotEmpty;
    final r = await _n.create(
      kind: TrackerKind.schoolProfile,
      title: name,
      fields: fields,
    );
    await saveSettings({
      'activeProfile': r.id,
      if (!had) 'defaultProfile': r.id,
    });
    return r;
  }

  Future<void> setActiveProfile(String id) =>
      saveSettings({'activeProfile': id});

  /// New top-level record tagged with the active profile.
  Map<String, Object?> profileField() {
    final p = ref.read(activeSchoolProfileProvider);
    final s = ref.read(schoolSettingsProvider);
    final def = defaultProfileId(s, ref.read(schoolProfilesProvider));
    return p == null || p.id == def ? const {} : {'profile': p.id};
  }

  /// The fronter to attribute new records to, when that's switched on.
  String? fronter() => ref.read(schoolSettingsProvider).associateFronting
      ? currentFronterIdFromRef(ref)
      : null;

  /// Sets an assignment's status. Finishing a recurring assignment adds
  /// its next occurrence (once).
  Future<void> setStatus(TrackerRecord a, String status) async {
    final s = ref.read(schoolSettingsProvider);
    final done = s.status(status).done;
    final wasDone = s.status(assignmentStatus(a)).done;
    await _n.save(
      a
          .copyWith(endedAt: done ? (a.endedAt ?? DateTime.now()) : null)
          .withFields({SchoolField.status: status}),
    );
    if (done && !wasDone && !a.flag('spawned')) {
      final next = nextOccurrence(a);
      if (next != null) {
        await _n.save(
          a
              .withFields({'spawned': true})
              .copyWith(endedAt: a.endedAt ?? DateTime.now())
              .withFields({SchoolField.status: status}),
        );
        final f = Map<String, Object?>.of(a.fields)
          ..remove(SchoolField.status)
          ..remove(SchoolField.earned)
          ..remove('spawned')
          ..remove('attachments');
        f['subtasks'] = [
          for (final t in subtasksOf(a)) Subtask(t.text, false).toJson(),
        ];
        await _n.create(
          kind: TrackerKind.schoolAssignment,
          title: a.title,
          body: a.body,
          parentId: a.parentId,
          occurredAt: next,
          memberId: a.memberId,
          fields: f,
        );
      }
    }
  }

  Future<void> logAttendance(
    TrackerRecord cls,
    String status, {
    DateTime? at,
    String? note,
  }) => _n.create(
    kind: TrackerKind.schoolAttendance,
    title: cls.title,
    parentId: cls.id,
    occurredAt: at ?? DateTime.now(),
    memberId: fronter(),
    fields: {'status': status, 'note': note},
  );

  Future<TrackerRecord> addItem(
    String type,
    String title, {
    String? parentId,
    Map<String, Object?> fields = const {},
    DateTime? at,
    DateTime? until,
  }) async {
    final existing = ref.read(schoolDataProvider).itemsOf(parentId, type);
    return _n.create(
      kind: TrackerKind.schoolItem,
      title: title,
      parentId: parentId,
      occurredAt: at,
      endedAt: until,
      sortOrder: existing.length,
      fields: {
        'type': type,
        if (parentId == null) ...profileField(),
        ...fields,
      },
    );
  }

  Future<void> toggleItem(TrackerRecord i) =>
      _n.save(i.withFields({'done': i.flag('done') ? null : true}));

  /// Daily routines reset each day: done means "done today".
  Future<void> toggleRoutine(TrackerRecord i, DateTime now) {
    final today = dayOnly(now).toIso8601String();
    final doneToday = i.str('doneOn') == today;
    return _n.save(i.withFields({'doneOn': doneToday ? null : today}));
  }

  Future<void> reorder(List<TrackerRecord> ordered) async {
    for (final (i, r) in ordered.indexed) {
      if (r.sortOrder != i) await _n.save(r.copyWith(sortOrder: i));
    }
  }

  Future<void> reviewFlashcard(TrackerRecord card, int quality) =>
      _n.save(card.withFields(reviewCard(card, quality, DateTime.now())));

  /// Records a class's current grade as a final grade for [term] and
  /// marks the class finished.
  Future<void> archiveClassGrade(TrackerRecord cls, String term) async {
    final d = ref.read(schoolDataProvider);
    final s = ref.read(schoolSettingsProvider);
    final pct = classGrade(cls, d.assignmentsOf(cls.id));
    await _n.create(
      kind: TrackerKind.schoolGrade,
      title: cls.title,
      occurredAt: DateTime.now(),
      fields: {
        'term': term,
        'classId': cls.id,
        'percent': pct,
        'letter': pct == null ? null : s.letter(pct),
        SchoolField.credits: cls.number(SchoolField.credits),
        'level': cls.str('level'),
        ...profileField(),
      },
    );
    await _n.save(cls.withFields({'finished': true}));
  }
}

/// [currentFronterId] for code holding a Ref rather than a WidgetRef.
String? currentFronterIdFromRef(Ref ref) {
  try {
    return ref.read(currentFronterProvider).value?.id;
  } catch (_) {
    return null;
  }
}

final schoolActionsProvider = Provider<SchoolActions>(SchoolActions.new);

/// Export of everything in School Life (all profiles) as JSON text.
String exportSchoolJson(Map<String, List<TrackerRecord>> byKind) => jsonEncode({
  'prismSchool': 1,
  for (final e in byKind.entries) e.key: [for (final r in e.value) r.toJson()],
});
