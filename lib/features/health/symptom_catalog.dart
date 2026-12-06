/// Searchable symptom vocabulary for Health check-ins.
///
/// Terms describe what someone notices; nothing here implies a diagnosis.
/// Ids are stored with each logged symptom together with the label shown at
/// the time, so renaming a term never changes what an old entry said.
library;

enum SymptomCategory {
  general,
  breathing,
  head,
  digestive,
  skin,
  muscles,
  urinary,
  sensation,
  joints,
  eyes,
  ears,
  dental,
  heart,
  menstrual,
  allergies,
  sleep,
  energy,
  mobility,
  cognitive,
  temperature,
  other,
}

String symptomCategoryLabel(SymptomCategory c, bool es) => switch (c) {
  SymptomCategory.general => es ? 'General' : 'General',
  SymptomCategory.breathing =>
    es ? 'Nariz, garganta y respiración' : 'Nose, throat & breathing',
  SymptomCategory.head =>
    es ? 'Cabeza, ojos, oídos y boca' : 'Head, eyes, ears & mouth',
  SymptomCategory.digestive => es ? 'Digestivo' : 'Digestive',
  SymptomCategory.skin => es ? 'Piel' : 'Skin',
  SymptomCategory.muscles =>
    es ? 'Músculos y articulaciones' : 'Muscles & joints',
  SymptomCategory.urinary => es ? 'Urinario' : 'Urinary',
  SymptomCategory.sensation =>
    es ? 'Sensación y coordinación' : 'Sensation & coordination',
  SymptomCategory.joints => es ? 'Articulaciones' : 'Joint discomfort',
  SymptomCategory.eyes => es ? 'Ojos' : 'Eyes',
  SymptomCategory.ears => es ? 'Oídos' : 'Ears',
  SymptomCategory.dental => es ? 'Dientes y boca' : 'Dental & oral',
  SymptomCategory.heart => es ? 'Corazón y circulación' : 'Heart & circulation',
  SymptomCategory.menstrual => es ? 'Menstruación' : 'Menstrual',
  SymptomCategory.allergies => es ? 'Alergias' : 'Allergies',
  SymptomCategory.sleep => es ? 'Sueño' : 'Sleep-related',
  SymptomCategory.energy => es ? 'Cansancio y energía' : 'Fatigue & energy',
  SymptomCategory.mobility => es ? 'Movilidad' : 'Mobility',
  SymptomCategory.cognitive => es ? 'Concentración y memoria' : 'Cognitive',
  SymptomCategory.temperature => es ? 'Temperatura' : 'Temperature',
  SymptomCategory.other => es ? 'Otros' : 'Other',
};

class SymptomTerm {
  const SymptomTerm(
    this.id,
    this.category,
    this.en,
    this.es, [
    this.synonyms = const [],
  ]);
  final String id;
  final SymptomCategory category;
  final String en;
  final String es;
  final List<String> synonyms;
  String label(bool es) => es ? this.es : en;
}

const _g = SymptomCategory.general;
const _b = SymptomCategory.breathing;
const _h = SymptomCategory.head;
const _d = SymptomCategory.digestive;
const _s = SymptomCategory.skin;
const _m = SymptomCategory.muscles;
const _u = SymptomCategory.urinary;
const _n = SymptomCategory.sensation;

const symptomCatalog = <SymptomTerm>[
  SymptomTerm('fatigue', _g, 'Fatigue', 'Cansancio', [
    'tired',
    'exhausted',
    'low energy',
    'worn out',
  ]),
  SymptomTerm('feverish', _g, 'Feverishness', 'Sensación de fiebre', [
    'fever',
    'hot',
    'temperature',
  ]),
  SymptomTerm('chills', _g, 'Chills', 'Escalofríos', ['shivering', 'cold']),
  SymptomTerm('sweating', _g, 'Sweating', 'Sudoración', [
    'sweats',
    'night sweats',
    'clammy',
  ]),
  SymptomTerm('weakness', _g, 'Weakness', 'Debilidad', ['weak', 'no strength']),
  SymptomTerm('unwell', _g, 'Feeling unwell', 'Malestar general', [
    'sick',
    'ill',
    'off',
    'under the weather',
  ]),
  SymptomTerm('congestion', _b, 'Congestion', 'Congestión', [
    'stuffy',
    'blocked nose',
    'stuffed up',
  ]),
  SymptomTerm('runny_nose', _b, 'Runny nose', 'Moqueo', [
    'dripping',
    'sniffles',
  ]),
  SymptomTerm('sore_throat', _b, 'Sore throat', 'Dolor de garganta', [
    'scratchy throat',
    'throat pain',
  ]),
  SymptomTerm('hoarseness', _b, 'Hoarseness', 'Ronquera', [
    'lost voice',
    'raspy',
  ]),
  SymptomTerm('cough', _b, 'Cough', 'Tos', [
    'coughing',
    'dry cough',
    'wet cough',
  ]),
  SymptomTerm('short_breath', _b, 'Shortness of breath', 'Falta de aire', [
    'breathless',
    'winded',
    'hard to breathe',
  ]),
  SymptomTerm('sneezing', _b, 'Sneezing', 'Estornudos', ['sneeze']),
  SymptomTerm('headache', _h, 'Headache', 'Dolor de cabeza', [
    'migraine',
    'head pain',
  ]),
  SymptomTerm('head_pressure', _h, 'Head pressure', 'Presión en la cabeza', [
    'pressure',
  ]),
  SymptomTerm('dizziness', _h, 'Dizziness', 'Mareo', [
    'lightheaded',
    'vertigo',
    'spinning',
    'woozy',
  ]),
  SymptomTerm(
    'light_sensitivity',
    _h,
    'Light sensitivity',
    'Sensibilidad a la luz',
    ['photophobia', 'bright light'],
  ),
  SymptomTerm('ringing', _h, 'Ringing in ears', 'Zumbido de oídos', [
    'tinnitus',
    'buzzing',
  ]),
  SymptomTerm('ear_fullness', _h, 'Ear fullness', 'Oídos tapados', [
    'blocked ears',
    'plugged ears',
  ]),
  SymptomTerm('dry_mouth', _h, 'Dry mouth', 'Boca seca', [
    'thirsty',
    'cotton mouth',
  ]),
  SymptomTerm(
    'taste_smell',
    _h,
    'Altered taste or smell',
    'Gusto u olfato alterado',
    ['loss of taste', 'loss of smell', 'metallic taste'],
  ),
  SymptomTerm('eye_irritation', _h, 'Eye irritation', 'Irritación ocular', [
    'itchy eyes',
    'red eyes',
    'watery eyes',
  ]),
  SymptomTerm('nausea', _d, 'Nausea', 'Náuseas', ['queasy', 'sick to stomach']),
  SymptomTerm('vomiting', _d, 'Vomiting', 'Vómitos', [
    'throwing up',
    'threw up',
  ]),
  SymptomTerm('reflux', _d, 'Reflux', 'Reflujo', [
    'heartburn',
    'acid',
    'indigestion',
  ]),
  SymptomTerm('cramping_gi', _d, 'Cramping', 'Retortijones', [
    'stomach cramps',
    'stomach ache',
  ]),
  SymptomTerm('bloating', _d, 'Bloating', 'Hinchazón', ['gas', 'bloated']),
  SymptomTerm('appetite', _d, 'Appetite changes', 'Cambios en el apetito', [
    'no appetite',
    'hungry',
    'not hungry',
  ]),
  SymptomTerm('constipation', _d, 'Constipation', 'Estreñimiento', [
    'bunged up',
  ]),
  SymptomTerm('diarrhea', _d, 'Diarrhea', 'Diarrea', [
    'diarrhoea',
    'loose stool',
    'upset stomach',
  ]),
  SymptomTerm('itching', _s, 'Itching', 'Picazón', ['itchy', 'itch']),
  SymptomTerm('burning_skin', _s, 'Burning', 'Ardor', ['stinging skin']),
  SymptomTerm('skin_tender', _s, 'Tenderness', 'Sensibilidad', ['sore skin']),
  SymptomTerm('redness', _s, 'Redness', 'Enrojecimiento', ['red', 'flushed']),
  SymptomTerm('dryness', _s, 'Dryness', 'Sequedad', ['dry skin', 'flaky']),
  SymptomTerm('rash', _s, 'Rash', 'Sarpullido', ['hives', 'bumps', 'spots']),
  SymptomTerm('swelling', _s, 'Swelling', 'Hinchazón', ['swollen', 'puffy']),
  SymptomTerm('aching', _m, 'Aching', 'Dolor sordo', [
    'body aches',
    'achy',
    'muscle ache',
  ]),
  SymptomTerm('stiffness', _m, 'Stiffness', 'Rigidez', ['stiff']),
  SymptomTerm('soreness', _m, 'Soreness', 'Agujetas / dolor', ['sore']),
  SymptomTerm(
    'cramping_muscle',
    _m,
    'Muscle cramping',
    'Calambres musculares',
    ['charley horse', 'spasm'],
  ),
  SymptomTerm('muscle_weakness', _m, 'Muscle weakness', 'Debilidad muscular', [
    'weak muscles',
  ]),
  SymptomTerm('restricted', _m, 'Restricted movement', 'Movimiento limitado', [
    'cant move',
    'limited range',
  ]),
  SymptomTerm('joint_pain', _m, 'Joint pain', 'Dolor articular', ['joints']),
  SymptomTerm('urgency', _u, 'Urgency', 'Urgencia', ['need to go']),
  SymptomTerm('frequency', _u, 'Frequency', 'Frecuencia', [
    'going often',
    'peeing a lot',
  ]),
  SymptomTerm('urinary_discomfort', _u, 'Discomfort', 'Molestia al orinar', [
    'burning when peeing',
    'stinging',
  ]),
  SymptomTerm('urinary_other', _u, 'Other observation', 'Otra observación', []),
  SymptomTerm('tingling', _n, 'Tingling', 'Hormigueo', ['pins and needles']),
  SymptomTerm('numbness', _n, 'Numbness', 'Entumecimiento', [
    'numb',
    'no feeling',
  ]),
  SymptomTerm('shakiness', _n, 'Shakiness', 'Temblores', [
    'shaky',
    'tremor',
    'trembling',
  ]),
  SymptomTerm('unsteadiness', _n, 'Unsteadiness', 'Inestabilidad', [
    'unsteady',
    'off balance',
    'wobbly',
    'clumsy',
  ]),
  // Joints
  SymptomTerm('joint_ache', SymptomCategory.joints, 'Joint ache', 'Dolor articular', ['joints hurt', 'arthralgia']),
  SymptomTerm('joint_stiff', SymptomCategory.joints, 'Joint stiffness', 'Rigidez articular', ['stiff joints', 'morning stiffness']),
  SymptomTerm('joint_swelling', SymptomCategory.joints, 'Joint swelling', 'Hinchazón articular', ['swollen joint', 'puffy knee']),
  SymptomTerm('joint_click', SymptomCategory.joints, 'Clicking or popping', 'Chasquidos', ['cracking', 'popping joints']),
  SymptomTerm('joint_unstable', SymptomCategory.joints, 'Joint feels unstable', 'Articulación inestable', ['gives way', 'subluxation', 'loose joint']),
  // Eyes
  SymptomTerm('eye_dry', SymptomCategory.eyes, 'Dry eyes', 'Ojos secos', ['gritty eyes']),
  SymptomTerm('eye_itch', SymptomCategory.eyes, 'Itchy eyes', 'Picor de ojos', ['itchy eyes']),
  SymptomTerm('eye_strain', SymptomCategory.eyes, 'Eye strain', 'Fatiga visual', ['tired eyes', 'screen eyes']),
  SymptomTerm('eye_blur', SymptomCategory.eyes, 'Blurry vision', 'Visión borrosa', ['blurred', 'fuzzy vision']),
  SymptomTerm('eye_light', SymptomCategory.eyes, 'Light sensitivity', 'Sensibilidad a la luz', ['photophobia', 'bright light hurts']),
  SymptomTerm('eye_watery', SymptomCategory.eyes, 'Watery eyes', 'Ojos llorosos', ['tearing']),
  // Ears
  SymptomTerm('ear_ache', SymptomCategory.ears, 'Earache', 'Dolor de oído', ['ear pain']),
  SymptomTerm('ear_ring', SymptomCategory.ears, 'Ringing in ears', 'Zumbido en los oídos', ['tinnitus', 'buzzing']),
  SymptomTerm('ear_full', SymptomCategory.ears, 'Ear fullness', 'Oído tapado', ['blocked ear', 'pressure in ear']),
  SymptomTerm('ear_muffled', SymptomCategory.ears, 'Muffled hearing', 'Audición apagada', ['hard of hearing', 'quiet sounds']),
  // Dental & oral
  SymptomTerm('toothache', SymptomCategory.dental, 'Toothache', 'Dolor de muelas', ['tooth pain']),
  SymptomTerm('gum_sore', SymptomCategory.dental, 'Sore gums', 'Encías doloridas', ['gums', 'bleeding gums']),
  SymptomTerm('jaw_pain', SymptomCategory.dental, 'Jaw pain', 'Dolor de mandíbula', ['tmj', 'clenching']),
  SymptomTerm('mouth_ulcer', SymptomCategory.dental, 'Mouth ulcer', 'Llaga en la boca', ['canker sore', 'mouth sore']),
  SymptomTerm('dry_mouth', SymptomCategory.dental, 'Dry mouth', 'Boca seca', ['thirsty mouth']),
  SymptomTerm('tooth_sensitive', SymptomCategory.dental, 'Sensitive teeth', 'Dientes sensibles', ['cold hurts teeth']),
  // Heart & circulation
  SymptomTerm('palpitations', SymptomCategory.heart, 'Palpitations', 'Palpitaciones', ['racing heart', 'pounding heart', 'fluttering']),
  SymptomTerm('chest_tight', SymptomCategory.heart, 'Chest tightness', 'Opresión en el pecho', ['tight chest']),
  SymptomTerm('lightheaded', SymptomCategory.heart, 'Lightheaded when standing', 'Mareo al levantarse', ['head rush', 'orthostatic']),
  SymptomTerm('cold_hands', SymptomCategory.heart, 'Cold hands or feet', 'Manos o pies fríos', ['cold extremities']),
  SymptomTerm('swollen_ankles', SymptomCategory.heart, 'Swollen ankles', 'Tobillos hinchados', ['puffy feet', 'edema']),
  // Menstrual
  SymptomTerm('cramps', SymptomCategory.menstrual, 'Period cramps', 'Cólicos menstruales', ['cramping', 'period pain']),
  SymptomTerm('heavy_flow', SymptomCategory.menstrual, 'Heavy flow', 'Flujo abundante', ['heavy period']),
  SymptomTerm('spotting', SymptomCategory.menstrual, 'Spotting', 'Manchado', []),
  SymptomTerm('breast_tender', SymptomCategory.menstrual, 'Breast tenderness', 'Sensibilidad en el pecho', ['sore chest']),
  SymptomTerm('bloating_cycle', SymptomCategory.menstrual, 'Cycle bloating', 'Hinchazón del ciclo', ['pms bloating']),
  // Allergies
  SymptomTerm('sneezing', SymptomCategory.allergies, 'Sneezing', 'Estornudos', ['achoo']),
  SymptomTerm('hives', SymptomCategory.allergies, 'Hives', 'Urticaria', ['welts', 'raised rash']),
  SymptomTerm('itchy_throat', SymptomCategory.allergies, 'Itchy throat', 'Picor de garganta', []),
  SymptomTerm('allergy_eyes', SymptomCategory.allergies, 'Allergy eyes', 'Ojos alérgicos', ['hay fever eyes']),
  SymptomTerm('food_reaction', SymptomCategory.allergies, 'Food reaction', 'Reacción a comida', ['ate something', 'intolerance']),
  // Sleep
  SymptomTerm('insomnia', SymptomCategory.sleep, 'Trouble falling asleep', 'Dificultad para dormir', ['insomnia', 'cant sleep']),
  SymptomTerm('waking', SymptomCategory.sleep, 'Waking in the night', 'Despertares nocturnos', ['woke up', 'restless night']),
  SymptomTerm('nightmares', SymptomCategory.sleep, 'Nightmares', 'Pesadillas', ['bad dreams']),
  SymptomTerm('oversleeping', SymptomCategory.sleep, 'Sleeping much more', 'Dormir mucho más', ['hypersomnia', 'oversleep']),
  SymptomTerm('unrefreshed', SymptomCategory.sleep, 'Unrefreshing sleep', 'Sueño poco reparador', ['woke tired']),
  // Fatigue & energy
  SymptomTerm('crash', SymptomCategory.energy, 'Energy crash', 'Bajón de energía', ['crash', 'pem', 'burnout']),
  SymptomTerm('heavy_limbs', SymptomCategory.energy, 'Heavy limbs', 'Extremidades pesadas', ['leaden']),
  SymptomTerm('drowsy', SymptomCategory.energy, 'Drowsiness', 'Somnolencia', ['sleepy', 'dozing']),
  SymptomTerm('restless', SymptomCategory.energy, 'Restlessness', 'Inquietud', ['wired', 'cant sit still']),
  // Mobility
  SymptomTerm('walk_hard', SymptomCategory.mobility, 'Trouble walking', 'Dificultad para caminar', ['limping', 'gait']),
  SymptomTerm('stairs_hard', SymptomCategory.mobility, 'Trouble with stairs', 'Dificultad con escaleras', ['stairs']),
  SymptomTerm('grip_weak', SymptomCategory.mobility, 'Weak grip', 'Agarre débil', ['dropping things']),
  SymptomTerm('range_limited', SymptomCategory.mobility, 'Limited movement', 'Movimiento limitado', ['cant bend', 'reduced range']),
  SymptomTerm('falls', SymptomCategory.mobility, 'Fall or near fall', 'Caída o casi caída', ['tripped', 'fell']),
  // Cognitive
  SymptomTerm('brain_fog', SymptomCategory.cognitive, 'Brain fog', 'Niebla mental', ['foggy', 'cloudy head']),
  SymptomTerm('forgetful', SymptomCategory.cognitive, 'Forgetfulness', 'Olvidos', ['memory', 'losing things']),
  SymptomTerm('focus_hard', SymptomCategory.cognitive, 'Hard to focus', 'Cuesta concentrarse', ['distracted', 'concentration']),
  SymptomTerm('word_finding', SymptomCategory.cognitive, 'Word-finding trouble', 'Dificultad para encontrar palabras', ['tip of tongue']),
  SymptomTerm('slow_thinking', SymptomCategory.cognitive, 'Slow thinking', 'Pensamiento lento', ['sluggish']),
  // Temperature
  SymptomTerm('too_hot', SymptomCategory.temperature, 'Feeling too hot', 'Demasiado calor', ['overheated', 'flushed']),
  SymptomTerm('too_cold', SymptomCategory.temperature, 'Feeling too cold', 'Demasiado frío', ['freezing', 'cant warm up']),
  SymptomTerm('hot_flash', SymptomCategory.temperature, 'Hot flash', 'Sofoco', ['hot flush']),
  SymptomTerm('temp_swings', SymptomCategory.temperature, 'Temperature swings', 'Cambios de temperatura', ['hot then cold']),
  SymptomTerm('pain_general', SymptomCategory.other, 'Pain', 'Dolor', [
    'hurts',
    'ache',
    'painful',
  ]),
];

final Map<String, SymptomTerm> symptomById = {
  for (final t in symptomCatalog) t.id: t,
};

/// Terms matching [query] by label or synonym, best matches first.
List<SymptomTerm> searchSymptoms(
  String query,
  bool es, {
  Iterable<SymptomTerm> custom = const [],
}) {
  final q = query.trim().toLowerCase();
  final all = [...custom, ...symptomCatalog];
  if (q.isEmpty) return all;
  int score(SymptomTerm t) {
    final l = t.label(es).toLowerCase();
    if (l == q) return 0;
    if (l.startsWith(q)) return 1;
    if (l.contains(q)) return 2;
    if (t.synonyms.any((s) => s.startsWith(q))) return 3;
    if (t.synonyms.any((s) => s.contains(q)) ||
        (es ? t.en : t.es).toLowerCase().contains(q))
      return 4;
    return 99;
  }

  final hits = [
    for (final t in all)
      if (score(t) < 99) t,
  ]..sort((a, b) => score(a).compareTo(score(b)));
  return hits;
}
