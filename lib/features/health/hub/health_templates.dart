import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';

/// Field types a logging template can hold.
abstract final class TField {
  static const symptoms = 'symptoms';
  static const severity = 'severity';
  static const choice = 'choice';
  static const multi = 'multi';
  static const slider = 'slider';
  static const rating = 'rating';
  static const check = 'check';
  static const number = 'number';
  static const text = 'text';
  static const date = 'date';
  static const time = 'time';
  static const values = [symptoms, severity, choice, multi, slider, rating, check, number, text, date, time];
}

/// One question in a template.
class TemplateField {
  const TemplateField({
    required this.id,
    required this.type,
    required this.label,
    this.options = const [],
    this.min = 0,
    this.max = 10,
    this.unit,
    this.required = false,
    this.defaultValue,
    this.showIf,
    this.category,
  });

  final String id;
  final String type;
  final String label;
  final List<String> options;
  final num min;
  final num max;
  final String? unit;
  final bool required;
  final Object? defaultValue;

  /// Shown only when another field has a given value: (fieldId, value).
  final (String, Object?)? showIf;

  /// For a symptoms field: a symptom category to start on.
  final String? category;

  bool visible(Map<String, Object?> answers) {
    final c = showIf;
    if (c == null) return true;
    final v = answers[c.$1];
    if (v is List) return v.contains(c.$2);
    return v == c.$2;
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'type': type,
    'label': label,
    if (options.isNotEmpty) 'options': options,
    'min': min,
    'max': max,
    'unit': ?unit,
    if (required) 'required': true,
    'default': ?defaultValue,
    if (showIf != null) 'showIf': [showIf!.$1, showIf!.$2],
    'category': ?category,
  };

  static TemplateField? fromJson(Object? j) {
    if (j is! Map || j['id'] is! String || j['type'] is! String) return null;
    final s = j['showIf'];
    return TemplateField(
      id: j['id'] as String,
      type: j['type'] as String,
      label: (j['label'] as String?) ?? '',
      options: [for (final o in (j['options'] as List?) ?? const []) if (o is String) o],
      min: (j['min'] as num?) ?? 0,
      max: (j['max'] as num?) ?? 10,
      unit: j['unit'] as String?,
      required: j['required'] == true,
      defaultValue: j['default'],
      showIf: s is List && s.length == 2 && s[0] is String ? (s[0] as String, s[1]) : null,
      category: j['category'] as String?,
    );
  }

  TemplateField copyWith({String? label, List<String>? options, bool? required, num? min, num? max, Object? defaultValue = _k, Object? showIf = _k}) => TemplateField(
    id: id,
    type: type,
    label: label ?? this.label,
    options: options ?? this.options,
    min: min ?? this.min,
    max: max ?? this.max,
    unit: unit,
    required: required ?? this.required,
    defaultValue: defaultValue == _k ? this.defaultValue : defaultValue,
    showIf: showIf == _k ? this.showIf : showIf as (String, Object?)?,
    category: category,
  );
}

const _k = Object();

class LogTemplate {
  const LogTemplate({required this.id, required this.title, required this.icon, required this.fields, this.builtIn = true, this.members = const [], this.record});
  final String id;
  final String title;
  final String icon;
  final List<TemplateField> fields;
  final bool builtIn;

  /// Headmates this template is assigned to (empty: everyone).
  final List<String> members;
  final TrackerRecord? record;

  Map<String, Object?> toJson() => {'title': title, 'icon': icon, 'fields': [for (final f in fields) f.toJson()], 'members': members};

  static LogTemplate fromRecord(TrackerRecord r) => LogTemplate(
    id: r.id,
    title: r.title,
    icon: r.str('icon') ?? 'clipboard',
    fields: [for (final f in (r.fields['fields'] as List?) ?? const []) ?TemplateField.fromJson(f)],
    builtIn: false,
    members: r.strings('members'),
    record: r,
  );

  static LogTemplate? fromJson(Map<String, dynamic> j, {String id = 'import'}) {
    final fields = [for (final f in (j['fields'] as List?) ?? const []) ?TemplateField.fromJson(f)];
    if (j['title'] is! String) return null;
    return LogTemplate(id: id, title: j['title'] as String, icon: (j['icon'] as String?) ?? 'clipboard', fields: fields, builtIn: false);
  }
}

// Shorthands for the built-ins.
TemplateField _sym([String? cat]) => TemplateField(id: 'symptoms', type: TField.symptoms, label: 'Symptoms', category: cat);
const _sev = TemplateField(id: 'severity', type: TField.severity, label: 'Overall severity');
const _notes = TemplateField(id: 'notes', type: TField.text, label: 'Notes');
const _energy = TemplateField(id: 'energy', type: TField.slider, label: 'Energy', min: 0, max: 10);
const _sleepQ = TemplateField(id: 'sleepQuality', type: TField.rating, label: 'Sleep quality', min: 1, max: 5);
const _stress = TemplateField(id: 'stress', type: TField.slider, label: 'Stress', min: 0, max: 10);
const _impact = TemplateField(id: 'impact', type: TField.multi, label: 'What it affected', options: ['Work or school', 'Chores', 'Sleep', 'Eating', 'Socialising', 'Moving around', 'Concentrating']);
const _triggers = TemplateField(id: 'triggers', type: TField.multi, label: 'Possible triggers', options: ['Weather', 'Food', 'Stress', 'Screens', 'Poor sleep', 'Activity', 'Smells', 'Noise', 'Cycle', 'Not sure']);
const _tried = TemplateField(id: 'tried', type: TField.text, label: 'What I tried');

final builtInTemplates = <LogTemplate>[
  LogTemplate(id: 'general', title: 'General health check-in', icon: 'heart', fields: [_sev, TemplateField(id: 'symptoms', type: TField.symptoms, label: 'Symptoms'), _energy, _sleepQ, _stress, _notes]),
  LogTemplate(id: 'headache', title: 'Headache diary', icon: 'brain', fields: [
    TemplateField(id: 'where', type: TField.multi, label: 'Where', options: ['Forehead', 'Temples', 'Behind eyes', 'Back of head', 'One side', 'All over']),
    TemplateField(id: 'feel', type: TField.choice, label: 'Feels like', options: ['Pressing', 'Throbbing', 'Stabbing', 'Dull', 'Tight band']),
    _sev, TemplateField(id: 'started', type: TField.time, label: 'Started at'), _triggers, _tried, _notes,
  ]),
  LogTemplate(id: 'migraine', title: 'Migraine diary', icon: 'lightning', fields: [
    TemplateField(id: 'aura', type: TField.check, label: 'Aura before it'),
    TemplateField(id: 'auraKind', type: TField.multi, label: 'Aura', options: ['Visual', 'Tingling', 'Speech', 'Other'], showIf: ('aura', true)),
    _sev,
    TemplateField(id: 'with', type: TField.multi, label: 'Along with it', options: ['Light sensitivity', 'Sound sensitivity', 'Nausea', 'Smell sensitivity', 'Dizziness']),
    TemplateField(id: 'hours', type: TField.number, label: 'How long', unit: 'hours'), _triggers, _tried, _notes,
  ]),
  LogTemplate(id: 'cold', title: 'Cold and flu symptoms', icon: 'thermometer', fields: [_sym('breathing'), _sev, TemplateField(id: 'temp', type: TField.number, label: 'Temperature', unit: '°'), _energy, _notes]),
  LogTemplate(id: 'allergy', title: 'Allergy symptoms', icon: 'flower', fields: [_sym('allergies'), _sev, TemplateField(id: 'exposure', type: TField.multi, label: 'Possible exposure', options: ['Pollen', 'Dust', 'Pets', 'Food', 'Mould', 'Not sure']), _tried, _notes]),
  LogTemplate(id: 'digestive', title: 'Digestive discomfort', icon: 'bowl', fields: [_sym('digestive'), _sev, TemplateField(id: 'meal', type: TField.text, label: 'Last meal'), TemplateField(id: 'appetite', type: TField.choice, label: 'Appetite', options: ['Usual', 'Lower', 'Higher', 'None']), _notes]),
  LogTemplate(id: 'chronic', title: 'Chronic pain', icon: 'pulse', fields: [_sym('muscles'), TemplateField(id: 'level', type: TField.slider, label: 'Pain level', min: 0, max: 10), _impact, _tried, _notes]),
  LogTemplate(id: 'joints', title: 'Joint discomfort', icon: 'bone', fields: [_sym('joints'), _sev, TemplateField(id: 'stiffMin', type: TField.number, label: 'Morning stiffness', unit: 'min'), _impact, _notes]),
  LogTemplate(id: 'muscle', title: 'Muscle soreness', icon: 'barbell', fields: [_sym('muscles'), _sev, TemplateField(id: 'after', type: TField.text, label: 'After what activity'), _notes]),
  LogTemplate(id: 'fatigue', title: 'Fatigue diary', icon: 'battery', fields: [_energy, _sym('energy'), _sleepQ, _impact, TemplateField(id: 'rested', type: TField.check, label: 'Rested today'), _notes]),
  LogTemplate(id: 'sleep', title: 'Sleep-related symptoms', icon: 'moon', fields: [_sym('sleep'), _sleepQ, TemplateField(id: 'wakings', type: TField.number, label: 'Times woken'), _notes]),
  LogTemplate(id: 'sensory', title: 'Sensory discomfort', icon: 'ear', fields: [
    TemplateField(id: 'senses', type: TField.multi, label: 'Senses involved', options: ['Sound', 'Light', 'Touch', 'Smell', 'Taste', 'Temperature']),
    _sev, TemplateField(id: 'where', type: TField.text, label: 'Where I was'), _tried, _notes,
  ]),
  LogTemplate(id: 'menstrual', title: 'Menstrual symptoms', icon: 'drop', fields: [_sym('menstrual'), _sev, TemplateField(id: 'flow', type: TField.choice, label: 'Flow', options: ['None', 'Spotting', 'Light', 'Medium', 'Heavy']), _notes]),
  LogTemplate(id: 'skin', title: 'Skin irritation', icon: 'hand', fields: [_sym('skin'), _sev, TemplateField(id: 'products', type: TField.text, label: 'New products or contact'), _notes]),
  LogTemplate(id: 'dental', title: 'Dental discomfort', icon: 'tooth', fields: [_sym('dental'), _sev, TemplateField(id: 'trigger', type: TField.multi, label: 'Worse with', options: ['Cold', 'Heat', 'Sweet', 'Chewing', 'Nothing']), _notes]),
  LogTemplate(id: 'respiratory', title: 'Respiratory symptoms', icon: 'wind', fields: [_sym('breathing'), _sev, TemplateField(id: 'spo2', type: TField.number, label: 'Oxygen reading', unit: '%'), _notes]),
  LogTemplate(id: 'recovery', title: 'Recovery diary', icon: 'leaf', fields: [
    TemplateField(id: 'compared', type: TField.choice, label: 'Compared with yesterday', options: ['Better', 'Same', 'Worse']),
    _energy, TemplateField(id: 'did', type: TField.multi, label: 'Today I managed', options: ['Rest', 'Gentle walk', 'Ate regularly', 'Drank water', 'Followed instructions']), _notes,
  ]),
  LogTemplate(id: 'medExperience', title: 'Medication experience', icon: 'pill', fields: [
    TemplateField(id: 'med', type: TField.text, label: 'Medication'),
    TemplateField(id: 'noticed', type: TField.multi, label: 'Noticed', options: ['Nothing unusual', 'Drowsy', 'Nauseous', 'Headache', 'Restless', 'Other']),
    TemplateField(id: 'tellClinician', type: TField.check, label: 'Want to mention this to a clinician or pharmacist'),
    _notes,
  ]),
  LogTemplate(id: 'apptPrep', title: 'Appointment preparation', icon: 'clipboard', fields: [
    TemplateField(id: 'questions', type: TField.text, label: 'Questions to ask'),
    TemplateField(id: 'changes', type: TField.text, label: 'What has changed since last time'),
    TemplateField(id: 'bring', type: TField.multi, label: 'Bring', options: ['ID', 'Insurance card', 'Medication list', 'Symptom diary', 'Support person']),
  ]),
  LogTemplate(id: 'morning', title: 'Morning check-in', icon: 'sun', fields: [_sleepQ, _energy, TemplateField(id: 'symptoms', type: TField.symptoms, label: 'Anything bothering me'), _notes]),
  LogTemplate(id: 'evening', title: 'Evening check-in', icon: 'moonStars', fields: [TemplateField(id: 'day', type: TField.rating, label: 'How the day went', min: 1, max: 5), _energy, _stress, TemplateField(id: 'symptoms', type: TField.symptoms, label: 'Symptoms today'), _notes]),
  LogTemplate(id: 'mobility', title: 'Mobility check-in', icon: 'person', fields: [_sym('mobility'), TemplateField(id: 'aids', type: TField.multi, label: 'Aids used', options: ['None', 'Cane', 'Crutches', 'Wheelchair', 'Brace', 'Other']), _impact, _notes]),
  LogTemplate(id: 'environment', title: 'Environmental sensitivity', icon: 'cloud', fields: [
    TemplateField(id: 'factors', type: TField.multi, label: 'Around me', options: ['Heat', 'Cold', 'Humidity', 'Smoke', 'Fragrance', 'Crowds', 'Bright light', 'Noise']),
    _sym(), _sev, _notes,
  ]),
  LogTemplate(id: 'episode', title: 'General illness episode', icon: 'firstAid', fields: [_sym(), _sev, TemplateField(id: 'day', type: TField.number, label: 'Day of illness'), TemplateField(id: 'temp', type: TField.number, label: 'Temperature', unit: '°'), _impact, _notes]),
  LogTemplate(id: 'blank', title: 'Custom blank template', icon: 'plus', fields: [_notes]),
];

final customLogTemplatesProvider = Provider<List<LogTemplate>>((ref) {
  final rs = ref.watch(trackerKindProvider(TrackerKind.healthTemplate)).value ?? const <TrackerRecord>[];
  return [for (final r in rs) LogTemplate.fromRecord(r)]..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
});

/// Templates for [member]: built-ins plus custom ones assigned to everyone
/// or to them.
final logTemplatesProvider = Provider.family<List<LogTemplate>, String?>((ref, member) => [
  for (final t in ref.watch(customLogTemplatesProvider)) if (t.members.isEmpty || (member != null && t.members.contains(member))) t,
  ...builtInTemplates,
]);

Future<TrackerRecord> saveLogTemplate(WidgetRef ref, LogTemplate t, {TrackerRecord? editing}) async {
  final n = ref.read(trackerNotifierProvider.notifier);
  if (editing != null) {
    final next = editing.copyWith(title: t.title).withFields(t.toJson());
    await n.save(next);
    return next;
  }
  return n.create(kind: TrackerKind.healthTemplate, title: t.title, isPrivate: true, fields: t.toJson());
}
