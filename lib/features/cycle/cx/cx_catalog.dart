/// Built-in vocabulary for Cycle logging: symptom categories, symptoms,
/// feelings, body areas and extra logging categories. Everything has an
/// English and Spanish label; user-defined items are stored as records.
library;

typedef CxLabel = (String en, String es);

class CxSymptomCategory {
  const CxSymptomCategory(this.key, this.label, this.symptoms);
  final String key;
  final CxLabel label;

  /// Symptom key → label.
  final Map<String, CxLabel> symptoms;
}

/// Physical symptoms, grouped. Keys from the old single list (cramps,
/// bloating, headache, …) are kept so existing logs keep their meaning.
const cxSymptomCategories = <CxSymptomCategory>[
  CxSymptomCategory(
    'pain',
    ('Pain & cramps', 'Dolor y cólicos'),
    {
      'cramps': ('Cramps', 'Cólicos'),
      'abdominal': ('Abdominal discomfort', 'Molestia abdominal'),
      'back_pain': ('Back pain', 'Dolor de espalda'),
      'ovulation_pain': ('Mid-cycle pain', 'Dolor a mitad de ciclo'),
      'pelvic_pressure': ('Pelvic pressure', 'Presión pélvica'),
    },
  ),
  CxSymptomCategory(
    'head',
    ('Head', 'Cabeza'),
    {
      'headache': ('Headache', 'Dolor de cabeza'),
      'migraine': ('Migraine', 'Migraña'),
      'dizziness': ('Dizziness', 'Mareo'),
    },
  ),
  CxSymptomCategory(
    'digestive',
    ('Digestion', 'Digestión'),
    {
      'bloating': ('Bloating', 'Hinchazón'),
      'nausea': ('Nausea', 'Náuseas'),
      'digestive': ('Digestive changes', 'Cambios digestivos'),
      'constipation': ('Constipation', 'Estreñimiento'),
      'diarrhea': ('Loose stools', 'Heces sueltas'),
      'cravings': ('Cravings', 'Antojos'),
    },
  ),
  CxSymptomCategory(
    'body',
    ('Body', 'Cuerpo'),
    {
      'fatigue': ('Fatigue', 'Cansancio'),
      'breast_tenderness': ('Breast or chest tenderness', 'Sensibilidad en pecho'),
      'muscle_aches': ('Muscle aches', 'Dolor muscular'),
      'joint': ('Joint discomfort', 'Molestia articular'),
      'swelling': ('Swelling', 'Hinchazón de extremidades'),
    },
  ),
  CxSymptomCategory(
    'skin',
    ('Skin', 'Piel'),
    {'acne': ('Breakouts', 'Granitos'), 'skin_changes': ('Other skin changes', 'Otros cambios en la piel')},
  ),
  CxSymptomCategory(
    'temperature',
    ('Temperature', 'Temperatura'),
    {
      'hot': ('Feeling hot', 'Sensación de calor'),
      'cold': ('Feeling cold', 'Sensación de frío'),
      'night_sweats': ('Night sweats', 'Sudores nocturnos'),
    },
  ),
  CxSymptomCategory(
    'sensory',
    ('Senses', 'Sentidos'),
    {
      'sensory_sensitivity': ('Sensory sensitivity', 'Sensibilidad sensorial'),
      'light_sensitivity': ('Light sensitivity', 'Sensibilidad a la luz'),
      'sound_sensitivity': ('Sound sensitivity', 'Sensibilidad al sonido'),
    },
  ),
  CxSymptomCategory(
    'sleep',
    ('Sleep', 'Sueño'),
    {
      'insomnia': ('Trouble sleeping', 'Dificultad para dormir'),
      'sleepy': ('Unusually sleepy', 'Más sueño de lo normal'),
      'vivid_dreams': ('Vivid dreams', 'Sueños intensos'),
    },
  ),
  CxSymptomCategory(
    'other',
    ('Other body signs', 'Otras señales'),
    {
      'discharge': ('Discharge', 'Flujo'),
      'libido_high': ('Higher libido', 'Más libido'),
      'libido_low': ('Lower libido', 'Menos libido'),
      'dysphoria': ('Dysphoria', 'Disforia'),
    },
  ),
  // Kept for older logs; shown under Feelings in new ones.
  CxSymptomCategory(
    'legacy_mood',
    ('Mood (older logs)', 'Ánimo (registros antiguos)'),
    {
      'mood_swings': ('Mood swings', 'Cambios de ánimo'),
      'irritability': ('Irritability', 'Irritabilidad'),
      'low_mood': ('Low mood', 'Ánimo bajo'),
      'anxiety': ('Anxiety', 'Ansiedad'),
    },
  ),
];

final Map<String, CxLabel> cxSymptomLabels = {for (final c in cxSymptomCategories) ...c.symptoms};

String? cxSymptomCategoryOf(String key) {
  for (final c in cxSymptomCategories) {
    if (c.symptoms.containsKey(key)) return c.key;
  }
  return null;
}

/// Emotional and cognitive experiences, rated 1–5. Mood itself and
/// dissociation are logged through Mood and Dissociation, not duplicated.
const cxFeelings = <String, CxLabel>{
  'sensitivity': ('Emotional sensitivity', 'Sensibilidad emocional'),
  'irritability': ('Irritability', 'Irritabilidad'),
  'anxiety': ('Anxiety', 'Ansiedad'),
  'motivation': ('Motivation', 'Motivación'),
  'energy': ('Energy', 'Energía'),
  'concentration': ('Concentration', 'Concentración'),
  'brain_fog': ('Brain fog', 'Niebla mental'),
  'overwhelm': ('Sensory overwhelm', 'Sobrecarga sensorial'),
  'social': ('Social energy', 'Energía social'),
  'stress': ('Stress', 'Estrés'),
};

/// Feelings where a higher number is easier (energy, motivation…); for the
/// rest a higher number means more of something hard.
const cxPositiveFeelings = {'motivation', 'energy', 'concentration', 'social'};

/// Body areas for symptoms (matching Health's body map region names where
/// they exist).
const cxBodyAreas = <String, CxLabel>{
  'head': ('Head', 'Cabeza'),
  'neck': ('Neck', 'Cuello'),
  'chest': ('Chest', 'Pecho'),
  'upper_abdomen': ('Upper abdomen', 'Abdomen superior'),
  'lower_abdomen': ('Lower abdomen', 'Abdomen inferior'),
  'pelvis': ('Pelvis', 'Pelvis'),
  'upper_back': ('Upper back', 'Espalda alta'),
  'lower_back': ('Lower back', 'Espalda baja'),
  'hips': ('Hips', 'Caderas'),
  'thighs': ('Thighs', 'Muslos'),
  'legs': ('Legs', 'Piernas'),
  'arms': ('Arms', 'Brazos'),
  'joints': ('Joints', 'Articulaciones'),
  'skin': ('Skin', 'Piel'),
  'whole_body': ('Whole body', 'Todo el cuerpo'),
};

/// Severity words for 1–3.
const cxSeverity = <int, CxLabel>{1: ('Mild', 'Leve'), 2: ('Moderate', 'Moderado'), 3: ('Strong', 'Fuerte')};

/// Logging categories the user can switch on or off.
const cxLogCategories = <String, CxLabel>{
  'flow': ('Bleeding & flow', 'Sangrado y flujo'),
  'symptoms': ('Physical symptoms', 'Síntomas físicos'),
  'feelings': ('Feelings & thinking', 'Emociones y mente'),
  'signs': ('Body signs (temperature, tests)', 'Señales (temperatura, pruebas)'),
  'sleep': ('Sleep quality', 'Calidad del sueño'),
  'hydration': ('Hydration', 'Hidratación'),
  'appetite': ('Appetite', 'Apetito'),
  'medication': ('Medication', 'Medicación'),
  'temperature': ('Temperature', 'Temperatura'),
  'activity': ('Physical activity', 'Actividad física'),
  'functioning': ('Daily functioning', 'Funcionamiento diario'),
  'care': ('Personal care', 'Autocuidado'),
  'discomfort': ('General discomfort', 'Malestar general'),
  'observations': ('Custom observations', 'Observaciones propias'),
};

const cxCareOptions = <String, CxLabel>{
  'rest': ('Rested', 'Descansé'),
  'heat': ('Heat pad', 'Calor'),
  'bath': ('Bath or shower', 'Baño o ducha'),
  'stretch': ('Gentle stretching', 'Estiramientos suaves'),
  'walk': ('Short walk', 'Paseo corto'),
  'comfort_food': ('Comfort food', 'Comida reconfortante'),
  'meds': ('Pain relief', 'Analgésico'),
  'quiet': ('Quiet time', 'Tiempo tranquilo'),
  'company': ('Company', 'Compañía'),
};

/// Calendar indicators the user can show or hide.
const cxIndicators = <String, CxLabel>{
  'period': ('Recorded period', 'Periodo registrado'),
  'estimated': ('Estimated period', 'Periodo estimado'),
  'spotting': ('Spotting', 'Manchado'),
  'flow': ('Flow intensity', 'Intensidad del flujo'),
  'fertile': ('Estimated fertile window', 'Ventana fértil estimada'),
  'ovulation': ('Estimated ovulation', 'Ovulación estimada'),
  'symptoms': ('Symptoms', 'Síntomas'),
  'mood': ('Mood check-ins', 'Registros de ánimo'),
  'medication': ('Medication', 'Medicación'),
  'appointments': ('Appointments', 'Citas'),
  'notes': ('Notes', 'Notas'),
  'events': ('Custom events', 'Eventos propios'),
};

/// Overview sections that can be hidden.
const cxDashboardSections = <String, CxLabel>{
  'status': ('Current cycle', 'Ciclo actual'),
  'timeline': ('Phase timeline', 'Línea de fases'),
  'today': ('Today’s log', 'Registro de hoy'),
  'insights': ('Insights', 'Observaciones'),
  'summary': ('Cycle summary', 'Resumen del ciclo'),
  'upcoming': ('Upcoming estimates', 'Próximas estimaciones'),
};

/// Neutral, general descriptions of the default phases. Not medical advice.
const cxPhaseInfo = <String, CxLabel>{
  'menstrual': (
    'The days of bleeding at the start of a cycle. Some people notice cramps, tiredness or lower energy; others notice little.',
    'Los días de sangrado al inicio del ciclo. Algunas personas notan cólicos, cansancio o menos energía; otras casi nada.',
  ),
  'follicular': (
    'From the end of bleeding until around ovulation. Energy often rises for some people, but experiences vary a lot.',
    'Desde el fin del sangrado hasta cerca de la ovulación. Para algunas personas la energía sube, pero varía mucho.',
  ),
  'ovulation': (
    'An estimated window when ovulation may happen. Prism can’t detect ovulation; this is a calendar estimate only.',
    'Una ventana estimada en la que podría ocurrir la ovulación. Prism no puede detectarla; es solo una estimación.',
  ),
  'luteal': (
    'From after ovulation until the next period. Some people notice premenstrual changes in mood, sleep or body.',
    'Desde después de la ovulación hasta el siguiente periodo. Algunas personas notan cambios premenstruales.',
  ),
};
