import 'package:prism_plurality/features/polls/hub/poll_model.dart';

/// A ready-made poll. [options] are (English, Spanish) pairs; [rules] and
/// [config] are copied into the new poll's settings.
class PollTemplate {
  const PollTemplate(
    this.id,
    this.group,
    this.category,
    this.en,
    this.es,
    this.format, {
    this.options = const [],
    this.config = const {},
    this.rules = const {},
    this.descEn,
    this.descEs,
  });

  final String id;
  final String group;
  final String category;
  final String en;
  final String es;
  final String format;
  final List<(String, String)> options;
  final Map<String, Object?> config;
  final Map<String, Object?> rules;
  final String? descEn;
  final String? descEs;
}

const templateGroups = [
  ('daily', 'Daily life', 'Vida diaria'),
  ('system', 'System', 'Sistema'),
  ('school', 'School', 'Estudios'),
  ('entertainment', 'Entertainment', 'Entretenimiento'),
  ('decision', 'Decisions', 'Decisiones'),
  ('planning', 'Planning', 'Planificación'),
  ('feedback', 'Feedback', 'Opiniones'),
  ('fun', 'Fun', 'Diversión'),
];

const _agree = [
  ('Strongly agree', 'Muy de acuerdo'),
  ('Agree', 'De acuerdo'),
  ('Neutral', 'Neutral'),
  ('Disagree', 'En desacuerdo'),
  ('Strongly disagree', 'Muy en desacuerdo'),
];


/// 64 built-in templates, 8 per group.
const pollTemplates = <PollTemplate>[
  // ── Daily life ──
  PollTemplate('eat', 'daily', 'food', 'What should we eat?', '¿Qué comemos?', PollFormats.single, options: [('Pasta', 'Pasta'), ('Tacos', 'Tacos'), ('Soup', 'Sopa'), ('Sandwiches', 'Bocadillos')], rules: {'allowSuggest': true}),
  PollTemplate('weekend', 'daily', 'daily', 'What should we do this weekend?', '¿Qué hacemos este fin de semana?', PollFormats.multiple, options: [('Rest at home', 'Descansar en casa'), ('Go for a walk', 'Salir a pasear'), ('See friends', 'Ver a amistades'), ('Creative project', 'Proyecto creativo'), ('Catch up on chores', 'Ponernos al día con tareas')]),
  PollTemplate('movie', 'daily', 'entertainment', 'Which movie should we watch?', '¿Qué película vemos?', PollFormats.single, options: [], rules: {'allowSuggest': true}, descEn: 'Add the films you’re considering.', descEs: 'Añade las películas que estáis pensando.'),
  PollTemplate('game', 'daily', 'gaming', 'Which game should we play?', '¿A qué jugamos?', PollFormats.single, options: [], rules: {'allowSuggest': true}),
  PollTemplate('listen', 'daily', 'entertainment', 'What should we listen to?', '¿Qué escuchamos?', PollFormats.single, options: [('Calm', 'Tranquila'), ('Upbeat', 'Animada'), ('A podcast', 'Un pódcast'), ('Silence', 'Silencio')]),
  PollTemplate('outfit', 'daily', 'daily', 'Which outfit should we choose?', '¿Qué ropa elegimos?', PollFormats.image, options: [('Outfit A', 'Conjunto A'), ('Outfit B', 'Conjunto B')], descEn: 'Add a photo to each option.', descEs: 'Añade una foto a cada opción.'),
  PollTemplate('where', 'daily', 'daily', 'Where should we go?', '¿Adónde vamos?', PollFormats.single, options: [('Park', 'Parque'), ('Library', 'Biblioteca'), ('Café', 'Cafetería'), ('Stay in', 'Quedarnos en casa')]),
  PollTemplate('cook', 'daily', 'food', 'What should we cook?', '¿Qué cocinamos?', PollFormats.ranking, options: [('Stir fry', 'Salteado'), ('Curry', 'Curry'), ('Omelette', 'Tortilla'), ('Salad', 'Ensalada')]),

  // ── System ──
  PollTemplate('meeting', 'system', 'scheduling', 'System meeting availability', 'Disponibilidad para reunión del sistema', PollFormats.availability, options: [], descEn: 'Add a few time slots to compare.', descEs: 'Añade algunas franjas para comparar.'),
  PollTemplate('sysname', 'system', 'organization', 'System name suggestions', 'Sugerencias de nombre del sistema', PollFormats.suggestion, options: []),
  PollTemplate('groupname', 'system', 'organization', 'Group name suggestions', 'Sugerencias de nombre de grupo', PollFormats.suggestion, options: []),
  PollTemplate('shared', 'system', 'system', 'Shared preferences', 'Preferencias compartidas', PollFormats.preference, options: [('Bedtime', 'Hora de dormir'), ('Room lighting', 'Luz de la habitación'), ('Background noise', 'Ruido de fondo')], config: {
    'choices': [
      ['Early', 'Late', 'No preference'],
      ['Bright', 'Dim', 'No preference'],
      ['Music', 'Quiet', 'No preference'],
    ],
  }),
  PollTemplate('orgfeedback', 'system', 'organization', 'System organization feedback', 'Opinión sobre la organización', PollFormats.matrix, options: [('Our groups make sense', 'Los grupos tienen sentido'), ('Profiles are up to date', 'Los perfiles están al día'), ('It’s easy to find things', 'Es fácil encontrar las cosas')], config: {'columns': ['Agree', 'Neutral', 'Disagree']}),
  PollTemplate('innerevent', 'system', 'headspace', 'Internal event planning', 'Planificar un evento interno', PollFormats.multiple, options: [('Headspace gathering', 'Reunión en el espacio interno'), ('Quiet time together', 'Tiempo tranquilo juntos'), ('Celebration', 'Celebración')]),
  PollTemplate('commprefs', 'system', 'communication', 'Communication preferences', 'Preferencias de comunicación', PollFormats.ranking, options: [('Chat messages', 'Mensajes de chat'), ('Notes', 'Notas'), ('Journal entries', 'Entradas del diario'), ('Bulletin board', 'Tablón')]),
  PollTemplate('appfeatures', 'system', 'app', 'App feature preferences', 'Preferencias de funciones de la app', PollFormats.budget, options: [('Fronting', 'Al frente'), ('Journal', 'Diario'), ('Habits', 'Hábitos'), ('Polls', 'Encuestas')], config: {'budget': 100}),

  // ── School ──
  PollTemplate('studytime', 'school', 'school', 'Study session availability', 'Disponibilidad para estudiar', PollFormats.availability, options: []),
  PollTemplate('assignprio', 'school', 'school', 'Assignment priorities', 'Prioridad de tareas', PollFormats.priority, options: [('Essay', 'Redacción'), ('Math homework', 'Deberes de mates'), ('Lab report', 'Informe de laboratorio')]),
  PollTemplate('topic', 'school', 'school', 'Project topic selection', 'Elegir tema del proyecto', PollFormats.suggestion, options: []),
  PollTemplate('extraprefs', 'school', 'activities', 'Extracurricular preferences', 'Preferencias de actividades', PollFormats.multiple, options: [('Band', 'Banda'), ('Sports', 'Deportes'), ('Art club', 'Club de arte'), ('Debate', 'Debate'), ('Volunteering', 'Voluntariado')]),
  PollTemplate('schoolevent', 'school', 'school', 'School event planning', 'Planificar evento escolar', PollFormats.single, options: [('Go', 'Ir'), ('Skip', 'No ir'), ('Go for part of it', 'Ir un rato')]),
  PollTemplate('clubideas', 'school', 'activities', 'Club activity suggestions', 'Ideas para el club', PollFormats.suggestion, options: []),
  PollTemplate('studymethod', 'school', 'school', 'Study method preferences', 'Métodos de estudio', PollFormats.stars, options: [('Flashcards', 'Tarjetas'), ('Practice tests', 'Exámenes de práctica'), ('Summaries', 'Resúmenes'), ('Study group', 'Grupo de estudio')], config: {'stars': 5}),
  PollTemplate('groupproj', 'school', 'school', 'Group project feedback', 'Opinión del trabajo en grupo', PollFormats.questionnaire, config: {
    'questions': [
      {'q': 'How did the project go overall?', 'kind': 'scale', 'min': 1, 'max': 5},
      {'q': 'Was work shared fairly?', 'kind': 'yesno'},
      {'q': 'What would you change next time?', 'kind': 'text'},
    ],
  }),

  // ── Entertainment ──
  PollTemplate('movienight', 'entertainment', 'entertainment', 'Movie night', 'Noche de cine', PollFormats.single, options: [('Comedy', 'Comedia'), ('Animated', 'Animación'), ('Mystery', 'Misterio'), ('Documentary', 'Documental')]),
  PollTemplate('genres', 'entertainment', 'entertainment', 'Music genre ranking', 'Ranking de géneros musicales', PollFormats.ranking, options: [('Pop', 'Pop'), ('Rock', 'Rock'), ('Hip-hop', 'Hip-hop'), ('Classical', 'Clásica'), ('Electronic', 'Electrónica')]),
  PollTemplate('character', 'entertainment', 'entertainment', 'Favorite character', 'Personaje favorito', PollFormats.single, options: [], rules: {'allowSuggest': true}),
  PollTemplate('favgame', 'entertainment', 'gaming', 'Favorite game', 'Juego favorito', PollFormats.single, options: [], rules: {'allowSuggest': true}),
  PollTemplate('books', 'entertainment', 'entertainment', 'Book recommendations', 'Recomendaciones de libros', PollFormats.suggestion, options: []),
  PollTemplate('playlist', 'entertainment', 'entertainment', 'Playlist selection', 'Elegir lista de reproducción', PollFormats.single, options: [('Focus', 'Concentración'), ('Chill', 'Relax'), ('Workout', 'Ejercicio'), ('Sing-along', 'Para cantar')]),
  PollTemplate('aesthetic', 'entertainment', 'creative', 'Favorite aesthetic', 'Estética favorita', PollFormats.image, options: [('Cottagecore', 'Cottagecore'), ('Space', 'Espacial'), ('Cozy', 'Acogedora')]),
  PollTemplate('weekendact', 'entertainment', 'fun', 'Weekend activity', 'Actividad de fin de semana', PollFormats.thisOrThat, options: [('Stay in', 'Quedarnos'), ('Go out', 'Salir')]),

  // ── Decisions ──
  PollTemplate('yesno', 'decision', 'system', 'Yes or no decision', 'Decisión sí o no', PollFormats.quick, options: [('Yes', 'Sí'), ('No', 'No'), ('Abstain', 'Abstención')], rules: {'allowAbstain': true}),
  PollTemplate('agreesurvey', 'decision', 'serious', 'Agreement survey', 'Encuesta de acuerdo', PollFormats.agreement, options: _agree),
  PollTemplate('priorank', 'decision', 'goals', 'Priority ranking', 'Ranking de prioridades', PollFormats.priority, options: []),
  PollTemplate('proposal', 'decision', 'system', 'Proposal approval', 'Aprobar una propuesta', PollFormats.quick, options: [('Approve', 'Aprobar'), ('Reject', 'Rechazar'), ('Abstain', 'Abstención')], rules: {'threshold': 50.0, 'allowAbstain': true}),
  PollTemplate('alternatives', 'decision', 'suggestions', 'Alternative suggestions', 'Propuestas alternativas', PollFormats.suggestion, options: []),
  PollTemplate('review', 'decision', 'system', 'Decision review', 'Revisar una decisión', PollFormats.single, options: [('Keep it', 'Mantenerla'), ('Adjust it', 'Ajustarla'), ('Undo it', 'Deshacerla')]),
  PollTemplate('followup', 'decision', 'system', 'Follow-up vote', 'Votación de seguimiento', PollFormats.single, options: [('Yes, go ahead', 'Sí, adelante'), ('Not yet', 'Todavía no')]),
  PollTemplate('consensus', 'decision', 'serious', 'Consensus check', 'Comprobar consenso', PollFormats.consensus, options: [('Support', 'Apoyo'), ('Stand aside', 'Me aparto'), ('Block', 'Bloqueo')]),

  // ── Planning ──
  PollTemplate('birthday', 'planning', 'events', 'Birthday planning', 'Planificar un cumpleaños', PollFormats.multiple, options: [('Cake', 'Tarta'), ('Small party', 'Fiesta pequeña'), ('Day out', 'Día fuera'), ('Quiet day', 'Día tranquilo')]),
  PollTemplate('eventdate', 'planning', 'events', 'Event scheduling', 'Fecha del evento', PollFormats.date, options: []),
  PollTemplate('availsurvey', 'planning', 'scheduling', 'Availability survey', 'Encuesta de disponibilidad', PollFormats.availability, options: []),
  PollTemplate('shopping', 'planning', 'shopping', 'Shopping priorities', 'Prioridades de compra', PollFormats.budget, options: [('Groceries', 'Comida'), ('Clothes', 'Ropa'), ('Hobbies', 'Aficiones'), ('Savings', 'Ahorro')], config: {'budget': 100}),
  PollTemplate('vacation', 'planning', 'events', 'Vacation preferences', 'Preferencias de vacaciones', PollFormats.preference, options: [('Place', 'Lugar'), ('Pace', 'Ritmo')], config: {
    'choices': [
      ['Beach', 'Mountains', 'City'],
      ['Relaxed', 'Busy', 'Mixed'],
    ],
  }),
  PollTemplate('creativeplan', 'planning', 'creative', 'Creative project planning', 'Planificar un proyecto creativo', PollFormats.ranking, options: [('Drawing', 'Dibujo'), ('Writing', 'Escritura'), ('Music', 'Música'), ('Crafts', 'Manualidades')]),
  PollTemplate('calendarpick', 'planning', 'scheduling', 'Calendar event selection', 'Elegir evento del calendario', PollFormats.time, options: []),
  PollTemplate('sharedgoal', 'planning', 'goals', 'Shared goal selection', 'Elegir una meta común', PollFormats.single, options: [('Sleep schedule', 'Horario de sueño'), ('Drink more water', 'Beber más agua'), ('Daily walk', 'Paseo diario'), ('Read more', 'Leer más')]),

  // ── Feedback ──
  PollTemplate('featurefb', 'feedback', 'feedback', 'Feature feedback', 'Opinión sobre una función', PollFormats.stars, options: [('Ease of use', 'Facilidad de uso'), ('Usefulness', 'Utilidad'), ('Looks', 'Aspecto')], config: {'stars': 5}),
  PollTemplate('satisfaction', 'feedback', 'feedback', 'Satisfaction survey', 'Encuesta de satisfacción', PollFormats.scale, config: {'min': 1, 'max': 10}),
  PollTemplate('experience', 'feedback', 'feedback', 'Experience rating', 'Valorar una experiencia', PollFormats.emoji, options: [('😍', '😍'), ('🙂', '🙂'), ('😐', '😐'), ('🙁', '🙁'), ('😣', '😣')]),
  PollTemplate('anonsuggest', 'feedback', 'suggestions', 'Anonymous suggestions', 'Sugerencias anónimas', PollFormats.feedback),
  PollTemplate('commfb', 'feedback', 'communication', 'Communication feedback', 'Opinión sobre la comunicación', PollFormats.matrix, options: [('We listen to each other', 'Nos escuchamos'), ('Decisions are clear', 'Las decisiones son claras'), ('I feel included', 'Me siento incluido')], config: {'columns': ['Agree', 'Neutral', 'Disagree']}),
  PollTemplate('checkin', 'feedback', 'daily', 'General check-in', 'Revisión general', PollFormats.questionnaire, config: {
    'questions': [
      {'q': 'How are you today?', 'kind': 'scale', 'min': 1, 'max': 5},
      {'q': 'Do you need anything?', 'kind': 'text'},
    ],
  }),
  PollTemplate('improve', 'feedback', 'suggestions', 'Improvement suggestions', 'Ideas para mejorar', PollFormats.open),
  PollTemplate('eventfb', 'feedback', 'events', 'Event feedback', 'Opinión del evento', PollFormats.slider, config: {'min': 0, 'max': 10, 'step': 1}),

  // ── Fun ──
  PollTemplate('wyr', 'fun', 'fun', 'Would you rather?', '¿Qué prefieres?', PollFormats.thisOrThat, options: [('Fly', 'Volar'), ('Be invisible', 'Ser invisible')]),
  PollTemplate('thisorthat', 'fun', 'fun', 'This or that', 'Esto o aquello', PollFormats.thisOrThat, options: [('Cats', 'Gatos'), ('Dogs', 'Perros')]),
  PollTemplate('color', 'fun', 'fun', 'Favorite color', 'Color favorito', PollFormats.single, options: [('Red', 'Rojo'), ('Blue', 'Azul'), ('Green', 'Verde'), ('Purple', 'Morado'), ('Yellow', 'Amarillo')]),
  PollTemplate('season', 'fun', 'fun', 'Favorite season', 'Estación favorita', PollFormats.single, options: [('Spring', 'Primavera'), ('Summer', 'Verano'), ('Autumn', 'Otoño'), ('Winter', 'Invierno')]),
  PollTemplate('animal', 'fun', 'fun', 'Favorite animal', 'Animal favorito', PollFormats.emoji, options: [('🐱', '🐱'), ('🐶', '🐶'), ('🐰', '🐰'), ('🦊', '🦊'), ('🐢', '🐢')]),
  PollTemplate('dessert', 'fun', 'food', 'Favorite dessert', 'Postre favorito', PollFormats.single, options: [('Ice cream', 'Helado'), ('Cake', 'Tarta'), ('Cookies', 'Galletas'), ('Fruit', 'Fruta')]),
  PollTemplate('aesthetictourney', 'fun', 'creative', 'Aesthetic tournament', 'Torneo de estéticas', PollFormats.tournament, options: [('Cottagecore', 'Cottagecore'), ('Dark academia', 'Dark academia'), ('Space', 'Espacial'), ('Y2K', 'Y2K')]),
  PollTemplate('qotd', 'fun', 'fun', 'Random question of the day', 'Pregunta del día', PollFormats.open, descEn: 'Ask anything — everyone answers in their own words.', descEs: 'Pregunta lo que quieras: cada cual responde a su manera.'),
];
