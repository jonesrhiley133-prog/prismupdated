import 'dart:convert';

import 'package:prism_plurality/domain/models/member_group.dart';
import 'package:prism_plurality/features/members/groups_hub/group_meta.dart';
import 'package:prism_plurality/features/members/providers/member_groups_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// A subgroup inside a template (may nest further).
class TemplateNode {
  const TemplateNode(this.name, this.emoji, [this.children = const []]);
  final String name;
  final String emoji;
  final List<TemplateNode> children;

  Map<String, Object?> toJson() => {
    'name': name,
    'emoji': emoji,
    if (children.isNotEmpty) 'children': [for (final c in children) c.toJson()],
  };
  static TemplateNode? fromJson(Object? j) {
    if (j is! Map || j['name'] is! String) return null;
    return TemplateNode(j['name'] as String, '${j['emoji'] ?? ''}', [
      for (final c in (j['children'] as List?) ?? const [])
        ?TemplateNode.fromJson(c),
    ]);
  }

  int get count => 1 + children.fold(0, (a, c) => a + c.count);
}

/// A ready-made group structure. Templates only create empty groups; any
/// rule they carry is off until the person turns it on.
class GroupTemplate {
  const GroupTemplate({
    required this.id,
    required this.category,
    required this.name,
    required this.emoji,
    required this.description,
    required this.accent,
    this.subgroups = const [],
    this.rule,
    this.tags = const [],
    this.saved = false,
  });
  final String id;
  final String category;
  final String name;
  final String emoji;
  final String description;

  /// Accent colour, also used for the template's banner band.
  final int accent;
  final List<TemplateNode> subgroups;

  /// Optional suggested rule (profile field, text); never applied unasked.
  final (String, String)? rule;
  final List<String> tags;

  /// Made by the person (saved from a group or imported).
  final bool saved;

  int get groupCount => 1 + subgroups.fold(0, (a, c) => a + c.count);

  Map<String, Object?> toJson() => {
    'id': id,
    'category': category,
    'name': name,
    'emoji': emoji,
    'description': description,
    'accent': accent,
    'subgroups': [for (final s in subgroups) s.toJson()],
    if (rule != null) 'rule': {'field': rule!.$1, 'value': rule!.$2},
    if (tags.isNotEmpty) 'tags': tags,
  };

  static GroupTemplate? fromJson(Object? j, {bool saved = true}) {
    if (j is! Map || j['name'] is! String) return null;
    final r = j['rule'];
    return GroupTemplate(
      id: '${j['id'] ?? 'saved-${j['name'].hashCode}'}',
      category: groupTemplateCategories.any((c) => c.$1 == j['category'])
          ? j['category'] as String
          : 'custom',
      name: j['name'] as String,
      emoji: '${j['emoji'] ?? '📁'}',
      description: '${j['description'] ?? ''}',
      accent: (j['accent'] as num?)?.toInt() ?? 0xFF8E7CC3,
      subgroups: [
        for (final s in (j['subgroups'] as List?) ?? const [])
          ?TemplateNode.fromJson(s),
      ],
      rule: r is Map && r['field'] is String && r['value'] is String
          ? (r['field'] as String, r['value'] as String)
          : null,
      tags: [
        for (final t in (j['tags'] as List?) ?? const [])
          if (t is String) t,
      ],
      saved: saved,
    );
  }

  GroupTemplate copyWith({
    String? id,
    String? name,
    String? emoji,
    String? description,
    int? accent,
    List<TemplateNode>? subgroups,
    String? category,
    bool? saved,
  }) => GroupTemplate(
    id: id ?? this.id,
    category: category ?? this.category,
    name: name ?? this.name,
    emoji: emoji ?? this.emoji,
    description: description ?? this.description,
    accent: accent ?? this.accent,
    subgroups: subgroups ?? this.subgroups,
    rule: rule,
    tags: tags,
    saved: saved ?? this.saved,
  );
}

/// Category key, English label, Spanish label, icon key.
const groupTemplateCategories = <(String, String, String, String)>[
  ('identity', 'Identity', 'Identidad', 'sparkle'),
  ('roles', 'Roles', 'Roles', 'shield'),
  ('ages', 'Ages', 'Edades', 'baby'),
  ('origins', 'Origins', 'Orígenes', 'tree'),
  ('sources', 'Sources', 'Fuentes', 'book'),
  ('fronting', 'Fronting', 'Frente', 'users'),
  ('availability', 'Availability', 'Disponibilidad', 'clock'),
  ('headspace', 'Headspace', 'Espacio interno', 'castle'),
  ('relationships', 'Relationships', 'Relaciones', 'heart'),
  ('interests', 'Interests', 'Intereses', 'star'),
  ('aesthetics', 'Aesthetics', 'Estéticas', 'paint'),
  ('communication', 'Communication', 'Comunicación', 'chat'),
  ('daily', 'Daily life', 'Vida diaria', 'sun'),
  ('organization', 'Organization', 'Organización', 'briefcase'),
  ('preferences', 'Personal preferences', 'Preferencias', 'flower'),
  ('custom', 'Custom', 'Personalizado', 'pin'),
];

String templateCategoryLabel(BuildContext c, String key) {
  for (final (k, en, es, _) in groupTemplateCategories) {
    if (k == key) return tr(c, en, es);
  }
  return key;
}

IconData templateCategoryIcon(String key) {
  for (final (k, _, _, icon) in groupTemplateCategories) {
    if (k == key) return iconChoices[icon] ?? PhosphorIcons.folder();
  }
  return PhosphorIcons.folder();
}

// ── Built-in library ──

TemplateNode _n(String name, String emoji, [List<TemplateNode> c = const []]) =>
    TemplateNode(name, emoji, c);

GroupTemplate _t(
  String cat,
  String id,
  String name,
  String emoji,
  int accent,
  String description,
  List<TemplateNode> subs, {
  (String, String)? rule,
}) => GroupTemplate(
  id: 'builtin.$cat.$id',
  category: cat,
  name: name,
  emoji: emoji,
  description: description,
  accent: accent,
  subgroups: subs,
  rule: rule,
);

const _lav = 0xFF8E7CC3,
    _blue = 0xFF5B8DEF,
    _teal = 0xFF3AA6A0,
    _green = 0xFF5FAE6B,
    _amber = 0xFFE0A23B,
    _rose = 0xFFD9668B,
    _coral = 0xFFE07A5F,
    _slate = 0xFF6C7A92,
    _plum = 0xFF9A5BA8;

final List<GroupTemplate> builtinGroupTemplates = [
  // Identity
  _t(
    'identity',
    'pronouns',
    'Pronouns',
    '🏷️',
    _lav,
    'Group members by the pronouns written on their profiles.',
    [
      _n('She/her', '🌸'),
      _n('He/him', '🌊'),
      _n('They/them', '🌿'),
      _n('Neopronouns', '✨'),
      _n('Any pronouns', '🌈'),
      _n('Mixed / changing', '🔄'),
    ],
  ),
  _t(
    'identity',
    'gender',
    'Gender',
    '⚧️',
    _lav,
    'Gender identities as each member describes them.',
    [
      _n('Women', '🌷'),
      _n('Men', '🌲'),
      _n('Nonbinary', '💛'),
      _n('Agender', '⚪'),
      _n('Genderfluid', '🌀'),
      _n('Questioning', '❔'),
    ],
  ),
  _t(
    'identity',
    'species',
    'Species',
    '🐾',
    _green,
    'Humans and non-human members.',
    [
      _n('Human', '🧑'),
      _n('Animal', '🐺'),
      _n('Fantasy creature', '🐉'),
      _n('Robot / AI', '🤖'),
      _n('Spirit / entity', '👻'),
      _n('Other', '🔮'),
    ],
  ),
  _t(
    'identity',
    'orientation',
    'Orientation',
    '💞',
    _rose,
    'Romantic and sexual orientations, if members want to share them.',
    [
      _n('Romantic', '💗'),
      _n('Sexual', '💜'),
      _n('Aspec', '🖤'),
      _n('Questioning', '❔'),
    ],
  ),
  _t(
    'identity',
    'culture',
    'Culture & heritage',
    '🌍',
    _teal,
    'Cultural backgrounds, languages and traditions members carry.',
    [
      _n('Languages', '🗣️'),
      _n('Traditions', '🕯️'),
      _n('Faith & spirituality', '🙏'),
    ],
  ),
  _t(
    'identity',
    'names',
    'Name styles',
    '✒️',
    _slate,
    'How members chose or received their names.',
    [
      _n('Given names', '📛'),
      _n('Chosen names', '🌟'),
      _n('Titles & roles', '🎖️'),
      _n('Nicknames', '😊'),
      _n('Unnamed', '❔'),
    ],
  ),
  _t(
    'identity',
    'selfimage',
    'Self-image',
    '🪞',
    _plum,
    'How members see themselves inside.',
    [
      _n('Similar to body', '🧍'),
      _n('Very different', '🎭'),
      _n('Changes', '🔄'),
      _n('Not sure', '❔'),
    ],
  ),

  // Roles
  _t(
    'roles',
    'core',
    'Core roles',
    '🛡️',
    _blue,
    'Common system roles. Members join only if you add them.',
    [
      _n('Hosts', '🏠'),
      _n('Protectors', '🛡️'),
      _n('Caretakers', '🤲'),
      _n('Gatekeepers', '🗝️'),
      _n('Memory holders', '📦'),
      _n('Persecutors', '⚡'),
    ],
  ),
  _t(
    'roles',
    'protectors',
    'Protectors',
    '🛡️',
    _blue,
    'Different kinds of protection in the system.',
    [
      _n('Physical', '💪'),
      _n('Emotional', '💗'),
      _n('Social', '🗣️'),
      _n('Fight responders', '🔥'),
      _n('Flight responders', '🏃'),
    ],
    rule: ('roles', 'protector'),
  ),
  _t(
    'roles',
    'caretakers',
    'Caretakers',
    '🤲',
    _green,
    'Members who look after others inside and out.',
    [
      _n('Littles care', '🧸'),
      _n('Comforters', '🫂'),
      _n('Healers', '🩹'),
      _n('Body care', '🛁'),
    ],
    rule: ('roles', 'caretaker'),
  ),
  _t(
    'roles',
    'functional',
    'Functional roles',
    '⚙️',
    _slate,
    'Who handles which part of everyday life.',
    [
      _n('Work', '💼'),
      _n('School', '🎓'),
      _n('Chores', '🧹'),
      _n('Money', '💰'),
      _n('Appointments', '📅'),
      _n('Driving', '🚗'),
    ],
  ),
  _t(
    'roles',
    'social',
    'Social roles',
    '🤝',
    _amber,
    'Members who handle people and conversations.',
    [
      _n('Friends', '👋'),
      _n('Family', '🏡'),
      _n('Partners', '💞'),
      _n('Strangers & public', '🏙️'),
      _n('Online', '💻'),
    ],
  ),
  _t(
    'roles',
    'internal',
    'Internal roles',
    '🏰',
    _plum,
    'Jobs that happen inside the headspace.',
    [
      _n('Mediators', '⚖️'),
      _n('Archivists', '📚'),
      _n('Guides', '🧭'),
      _n('Builders', '🔨'),
      _n('Watchers', '👁️'),
    ],
    rule: ('internalRoles', ''),
  ),
  _t(
    'roles',
    'trauma',
    'Trauma-related roles',
    '🌧️',
    _slate,
    'Members connected to hard memories. Private by default is wise.',
    [_n('Trauma holders', '📦'), _n('Fragments', '🧩'), _n('Avoiders', '🚪')],
  ),
  _t(
    'roles',
    'leadership',
    'Leadership',
    '👑',
    _amber,
    'Decision makers and councils.',
    [_n('Council', '🪑'), _n('Leaders', '👑'), _n('Advisors', '📜')],
  ),

  // Ages
  _t(
    'ages',
    'agegroups',
    'Age groups',
    '🎂',
    _amber,
    'Adults, middles, littles and age sliders.',
    [
      _n('Adults', '🧑'),
      _n('Middles', '🧒'),
      _n('Littles', '🧸'),
      _n('Age sliders', '🎚️'),
    ],
  ),
  _t('ages', 'detailed', 'Detailed ages', '📏', _amber, 'Finer age ranges.', [
    _n('Littles (0–6)', '🍼'),
    _n('Children (7–12)', '🎈'),
    _n('Teens (13–17)', '🎧'),
    _n('Young adults (18–25)', '🎒'),
    _n('Adults (26–59)', '☕'),
    _n('Elders (60+)', '🍵'),
    _n('Ageless', '♾️'),
  ]),
  _t(
    'ages',
    'littles',
    'Littles space',
    '🧸',
    _rose,
    'Organise littles by what keeps them safe and happy.',
    [
      _n('Need supervision', '👀'),
      _n('Can front briefly', '⏱️'),
      _n('Bedtime routines', '🌙'),
      _n('Favourite toys', '🧸'),
    ],
  ),
  _t(
    'ages',
    'teens',
    'Teens',
    '🎧',
    _blue,
    'Teen members and what they need.',
    [_n('School-age', '📓'), _n('Independent', '🛹'), _n('Need support', '🫂')],
  ),
  _t(
    'ages',
    'sliders',
    'Age sliding',
    '🎚️',
    _teal,
    'Members whose age changes, and what shifts it.',
    [
      _n('Slides younger', '⬇️'),
      _n('Slides older', '⬆️'),
      _n('Triggers', '⚠️'),
    ],
  ),
  _t(
    'ages',
    'ageless',
    'Ageless & unknown',
    '♾️',
    _slate,
    'Members without a clear age.',
    [_n('Ageless', '♾️'), _n('Unknown', '❔'), _n('Non-human time', '🌌')],
  ),

  // Origins
  _t(
    'origins',
    'formation',
    'Formation',
    '🌱',
    _green,
    'How members came to be, in their own words.',
    [
      _n('Split', '💔'),
      _n('Formed', '🌱'),
      _n('Emerged slowly', '🌅'),
      _n('Unknown', '❔'),
    ],
  ),
  _t(
    'origins',
    'timeline',
    'Arrival timeline',
    '🗓️',
    _teal,
    'When members were first noticed.',
    [
      _n('Childhood', '🧸'),
      _n('Teen years', '🎧'),
      _n('Adulthood', '☕'),
      _n('Recent', '🆕'),
      _n('Always here', '♾️'),
    ],
  ),
  _t(
    'origins',
    'endo',
    'Endogenic & mixed',
    '🌀',
    _plum,
    'For systems with endogenic or mixed origins.',
    [
      _n('Endogenic', '🌀'),
      _n('Traumagenic', '🌧️'),
      _n('Mixed', '🔀'),
      _n('Prefer not to say', '🤐'),
    ],
  ),
  _t(
    'origins',
    'subsystems',
    'Subsystems',
    '🪐',
    _lav,
    'Subsystems and sidesystems with nested members.',
    [
      _n('Subsystem A', '🔵', [_n('Core', '⭐'), _n('Branch', '🌿')]),
      _n('Subsystem B', '🟣'),
      _n('Sidesystems', '↔️'),
    ],
  ),
  _t(
    'origins',
    'splits',
    'Splits & fragments',
    '🧩',
    _slate,
    'Track who split from whom.',
    [
      _n('Original members', '🌳'),
      _n('Splits', '🌿'),
      _n('Fragments', '🧩'),
      _n('Fusions', '🔗'),
    ],
  ),
  _t(
    'origins',
    'walkins',
    'Walk-ins',
    '🚪',
    _coral,
    'Members who arrived from elsewhere, as they describe it.',
    [_n('Walk-ins', '🚪'), _n('Visitors', '👋'), _n('Returned', '🔁')],
  ),

  // Sources
  _t(
    'sources',
    'fictives',
    'Fictives',
    '📖',
    _blue,
    'Members based on characters, grouped by source.',
    [
      _n('Books', '📚'),
      _n('Games', '🎮'),
      _n('Anime & manga', '🌸'),
      _n('Films & TV', '🎬'),
      _n('Comics', '💥'),
      _n('Original characters', '✏️'),
    ],
  ),
  _t(
    'sources',
    'factives',
    'Factives',
    '🧾',
    _teal,
    'Members based on real people.',
    [
      _n('Public figures', '🎤'),
      _n('Historical', '🏛️'),
      _n('Known personally', '🤝'),
    ],
  ),
  _t(
    'sources',
    'fandoms',
    'Fandoms',
    '🎮',
    _plum,
    'One group per fandom; add your own.',
    [_n('Fandom 1', '1️⃣'), _n('Fandom 2', '2️⃣'), _n('Fandom 3', '3️⃣')],
  ),
  _t(
    'sources',
    'introjects',
    'Introjects',
    '🪞',
    _lav,
    'Introjects of all kinds.',
    [
      _n('Fictional', '📖'),
      _n('Factual', '🧾'),
      _n('Concepts', '💡'),
      _n('Objects & places', '🏠'),
    ],
  ),
  _t(
    'sources',
    'canon',
    'Canon status',
    '📜',
    _slate,
    'How closely members match their source.',
    [
      _n('Canon-accurate', '✅'),
      _n('Diverged', '↪️'),
      _n('Fused with source', '🔗'),
      _n('Unsure', '❔'),
    ],
  ),
  _t(
    'sources',
    'sourcecontact',
    'Source feelings',
    '💭',
    _rose,
    'How members feel about their source material.',
    [_n('Like engaging', '😊'), _n('Avoid source', '🙈'), _n('Mixed', '😐')],
  ),

  // Fronting
  _t(
    'fronting',
    'frequency',
    'Front frequency',
    '📊',
    _blue,
    'How often members tend to front.',
    [
      _n('Daily', '☀️'),
      _n('Weekly', '📆'),
      _n('Occasionally', '🌦️'),
      _n('Rarely', '🌑'),
      _n('Never front', '🚫'),
    ],
  ),
  _t(
    'fronting',
    'cofront',
    'Co-fronting',
    '👥',
    _teal,
    'Who fronts together.',
    [_n('Common pairs', '👯'), _n('Groups', '👪'), _n('Solo only', '🧍')],
  ),
  _t(
    'fronting',
    'skills',
    'Front skills',
    '🧰',
    _amber,
    'What members are comfortable doing while fronting.',
    [
      _n('Can drive', '🚗'),
      _n('Can work', '💼'),
      _n('Can socialise', '🗣️'),
      _n('Can do medical', '🩺'),
      _n('Needs help', '🆘'),
    ],
  ),
  _t(
    'fronting',
    'situations',
    'Front situations',
    '🎭',
    _plum,
    'Who tends to front where.',
    [
      _n('Home', '🏠'),
      _n('Work / school', '🏢'),
      _n('Public', '🏙️'),
      _n('Stressful moments', '⚡'),
      _n('Night', '🌙'),
    ],
  ),
  _t(
    'fronting',
    'triggers',
    'Switch triggers',
    '⚠️',
    _coral,
    'Members connected to particular triggers.',
    [
      _n('Sensory', '👂'),
      _n('Emotional', '💔'),
      _n('Social', '🗣️'),
      _n('Dates & seasons', '📅'),
    ],
  ),
  _t(
    'fronting',
    'blending',
    'Blending',
    '🌫️',
    _slate,
    'Members who blend or share awareness.',
    [
      _n('Often blend', '🌫️'),
      _n('Co-conscious', '👁️'),
      _n('Passive influence', '🌬️'),
    ],
  ),
  _t(
    'fronting',
    'rotation',
    'Front rotation',
    '🔄',
    _green,
    'A planned schedule of who fronts.',
    [
      _n('Mornings', '🌅'),
      _n('Afternoons', '🌤️'),
      _n('Evenings', '🌆'),
      _n('Weekends', '🛋️'),
    ],
  ),

  // Availability
  _t(
    'availability',
    'status',
    'Current status',
    '🟢',
    _green,
    'Who is around right now.',
    [
      _n('Active', '🟢'),
      _n('Nearby', '🟡'),
      _n('Resting', '🔵'),
      _n('Dormant', '⚫'),
      _n('Unknown', '❔'),
    ],
  ),
  _t(
    'availability',
    'dormancy',
    'Dormancy',
    '💤',
    _slate,
    'Members who are dormant or returning.',
    [
      _n('Dormant', '💤'),
      _n('Waking', '🌅'),
      _n('Returned', '🔁'),
      _n('Integrated', '🔗'),
    ],
  ),
  _t(
    'availability',
    'contact',
    'Contactable',
    '📞',
    _blue,
    'Who can be reached inside.',
    [
      _n('Easy to reach', '✅'),
      _n('Sometimes', '🌗'),
      _n('Hard to reach', '🚫'),
    ],
  ),
  _t(
    'availability',
    'energy',
    'Energy levels',
    '🔋',
    _amber,
    'Group by usual energy.',
    [_n('High energy', '⚡'), _n('Steady', '🔋'), _n('Low energy', '🪫')],
  ),
  _t(
    'availability',
    'seasonal',
    'Seasonal',
    '🍂',
    _coral,
    'Members more present at certain times of year.',
    [
      _n('Spring', '🌷'),
      _n('Summer', '☀️'),
      _n('Autumn', '🍂'),
      _n('Winter', '❄️'),
    ],
  ),
  _t(
    'availability',
    'oncall',
    'On call',
    '🚨',
    _rose,
    'Who can step in when needed.',
    [
      _n('Emergencies', '🚨'),
      _n('Backup fronters', '🔁'),
      _n('Night shift', '🌙'),
    ],
  ),

  // Headspace
  _t(
    'headspace',
    'locations',
    'Headspace locations',
    '🏰',
    _plum,
    'Where members live inside.',
    [
      _n('Main house', '🏠'),
      _n('Garden', '🌳'),
      _n('Library', '📚'),
      _n('Safe room', '🛏️'),
      _n('Wilds', '🏔️'),
      _n('Unknown', '❔'),
    ],
  ),
  _t(
    'headspace',
    'houses',
    'Houses & rooms',
    '🏘️',
    _teal,
    'Nested houses with rooms inside.',
    [
      _n('House one', '🏠', [_n('Upstairs', '⬆️'), _n('Downstairs', '⬇️')]),
      _n('House two', '🏡'),
      _n('Shared spaces', '🛋️'),
    ],
  ),
  _t(
    'headspace',
    'worlds',
    'Inner worlds',
    '🌌',
    _lav,
    'Separate worlds or layers.',
    [_n('Surface', '🌊'), _n('Middle', '🌫️'), _n('Deep', '🌑')],
  ),
  _t(
    'headspace',
    'safety',
    'Headspace safety',
    '🛟',
    _green,
    'Who is safe and where.',
    [
      _n('Safe spaces', '🛟'),
      _n('Restricted areas', '🚧'),
      _n('Guarded', '🛡️'),
    ],
  ),
  _t(
    'headspace',
    'awareness',
    'Awareness',
    '👁️',
    _blue,
    'Who is aware of the outside.',
    [_n('Fully aware', '👁️'), _n('Partly aware', '🌗'), _n('Unaware', '🙈')],
  ),
  _t(
    'headspace',
    'families',
    'Inner households',
    '🏡',
    _amber,
    'Members who live together inside.',
    [_n('Household 1', '🏠'), _n('Household 2', '🏡'), _n('Live alone', '🧍')],
  ),

  // Relationships
  _t(
    'relationships',
    'families',
    'Inner families',
    '👪',
    _rose,
    'Siblings, parents and chosen family inside.',
    [_n('Siblings', '👫'), _n('Parents', '👪'), _n('Chosen family', '🫶')],
  ),
  _t(
    'relationships',
    'partners',
    'Partners',
    '💞',
    _rose,
    'Couples and polycules inside the system.',
    [_n('Couples', '💑'), _n('Polycules', '💞'), _n('Crushes', '💓')],
  ),
  _t(
    'relationships',
    'friends',
    'Friend groups',
    '🫂',
    _amber,
    'Close friendships.',
    [
      _n('Best friends', '🫶'),
      _n('Friend circle', '⭕'),
      _n('Acquaintances', '👋'),
    ],
  ),
  _t(
    'relationships',
    'outside',
    'Outside relationships',
    '🌐',
    _blue,
    'Who knows whom outside.',
    [
      _n('Family', '🏡'),
      _n('Friends', '👋'),
      _n('Partners', '💞'),
      _n('Coworkers', '💼'),
      _n('Therapist', '🩺'),
    ],
  ),
  _t(
    'relationships',
    'conflict',
    'Tensions',
    '⚡',
    _coral,
    'Keep track of members who need space from each other.',
    [_n('Need space', '↔️'), _n('Working it out', '🛠️'), _n('Resolved', '🤝')],
  ),
  _t(
    'relationships',
    'mentors',
    'Mentors & students',
    '🎓',
    _teal,
    'Members teaching each other.',
    [_n('Mentors', '🧑‍🏫'), _n('Learners', '📓')],
  ),
  _t(
    'relationships',
    'pets',
    'Inner pets',
    '🐾',
    _green,
    'Companions and pets in the headspace.',
    [_n('Pets', '🐶'), _n('Companions', '🐉'), _n('Caretakers', '🤲')],
  ),

  // Interests
  _t(
    'interests',
    'hobbies',
    'Hobbies',
    '🎨',
    _coral,
    'Shared hobbies.',
    [
      _n('Art', '🎨'),
      _n('Music', '🎵'),
      _n('Writing', '✍️'),
      _n('Gaming', '🎮'),
      _n('Sports', '⚽'),
      _n('Crafts', '🧶'),
      _n('Cooking', '🍳'),
    ],
    rule: ('hobbies', ''),
  ),
  _t(
    'interests',
    'music',
    'Music taste',
    '🎵',
    _plum,
    'Group by favourite music.',
    [
      _n('Pop', '🎤'),
      _n('Rock & metal', '🎸'),
      _n('Hip hop', '🎧'),
      _n('Classical', '🎻'),
      _n('Electronic', '🎛️'),
      _n('Folk', '🪕'),
    ],
    rule: ('favMusic', ''),
  ),
  _t('interests', 'games', 'Games', '🎮', _blue, 'Who plays what.', [
    _n('Video games', '🕹️'),
    _n('Board games', '🎲'),
    _n('Tabletop RPGs', '🐉'),
    _n('Puzzles', '🧩'),
  ]),
  _t(
    'interests',
    'media',
    'Media',
    '🎬',
    _slate,
    'Books, shows and films members love.',
    [
      _n('Books', '📚'),
      _n('Shows', '📺'),
      _n('Films', '🎬'),
      _n('Podcasts', '🎙️'),
    ],
    rule: ('favMedia', ''),
  ),
  _t(
    'interests',
    'learning',
    'Learning',
    '🧠',
    _teal,
    'Subjects members are studying.',
    [
      _n('Languages', '🗣️'),
      _n('Science', '🔬'),
      _n('History', '🏛️'),
      _n('Maths', '➗'),
      _n('Arts', '🎭'),
    ],
  ),
  _t('interests', 'outdoors', 'Outdoors', '🏕️', _green, 'Nature lovers.', [
    _n('Hiking', '🥾'),
    _n('Gardening', '🌱'),
    _n('Animals', '🐦'),
    _n('Water', '🌊'),
  ]),
  _t(
    'interests',
    'special',
    'Special interests',
    '⭐',
    _amber,
    'Deep interests, one group each.',
    [_n('Interest 1', '1️⃣'), _n('Interest 2', '2️⃣'), _n('Interest 3', '3️⃣')],
  ),

  // Aesthetics
  _t(
    'aesthetics',
    'styles',
    'Aesthetics',
    '🎀',
    _rose,
    'Visual styles members identify with.',
    [
      _n('Soft', '🎀'),
      _n('Dark', '🖤'),
      _n('Cottagecore', '🍄'),
      _n('Cyber', '💾'),
      _n('Vintage', '📻'),
      _n('Nature', '🌿'),
    ],
  ),
  _t(
    'aesthetics',
    'colours',
    'Colour palette',
    '🎨',
    _lav,
    'Group by favourite colours.',
    [
      _n('Reds', '🔴'),
      _n('Oranges', '🟠'),
      _n('Yellows', '🟡'),
      _n('Greens', '🟢'),
      _n('Blues', '🔵'),
      _n('Purples', '🟣'),
      _n('Neutrals', '⚪'),
    ],
    rule: ('favColors', ''),
  ),
  _t('aesthetics', 'elements', 'Elements', '🔥', _coral, 'Elemental themes.', [
    _n('Fire', '🔥'),
    _n('Water', '💧'),
    _n('Earth', '🪨'),
    _n('Air', '🌬️'),
    _n('Light', '☀️'),
    _n('Shadow', '🌑'),
  ]),
  _t(
    'aesthetics',
    'seasons',
    'Seasonal vibes',
    '🍁',
    _amber,
    'Members by the season they feel like.',
    [
      _n('Spring', '🌸'),
      _n('Summer', '🌞'),
      _n('Autumn', '🍁'),
      _n('Winter', '⛄'),
    ],
  ),
  _t(
    'aesthetics',
    'celestial',
    'Celestial',
    '🌙',
    _plum,
    'Sun, moon and stars.',
    [_n('Sun', '☀️'), _n('Moon', '🌙'), _n('Stars', '⭐'), _n('Void', '🌌')],
  ),
  _t(
    'aesthetics',
    'fashion',
    'Fashion',
    '👗',
    _rose,
    'Clothing preferences when fronting.',
    [
      _n('Casual', '👕'),
      _n('Formal', '👔'),
      _n('Alternative', '⛓️'),
      _n('Cosy', '🧣'),
      _n('Sporty', '👟'),
    ],
  ),

  // Communication
  _t(
    'communication',
    'styles',
    'Communication styles',
    '💬',
    _blue,
    'How members prefer to talk.',
    [
      _n('Verbal', '🗣️'),
      _n('Written', '✍️'),
      _n('Nonverbal', '🤲'),
      _n('Emoji & images', '😀'),
      _n('Through others', '🔁'),
    ],
    rule: ('communication', ''),
  ),
  _t(
    'communication',
    'languages',
    'Languages',
    '🗣️',
    _teal,
    'Languages members speak.',
    [
      _n('English', '🇬🇧'),
      _n('Spanish', '🇪🇸'),
      _n('Sign language', '🤟'),
      _n('Other languages', '🌐'),
    ],
  ),
  _t(
    'communication',
    'channels',
    'Inner channels',
    '📡',
    _plum,
    'How messages travel inside.',
    [
      _n('Board readers', '📌'),
      _n('Journal writers', '📓'),
      _n('Head talkers', '💭'),
    ],
  ),
  _t(
    'communication',
    'tone',
    'Tone indicators',
    '🔤',
    _slate,
    'Members who appreciate tone tags or plain language.',
    [
      _n('Uses tone tags', '/j'),
      _n('Plain language', '📄'),
      _n('Needs patience', '⏳'),
    ],
  ),
  _t(
    'communication',
    'comfort',
    'Talking comfort',
    '🫧',
    _green,
    'How comfortable members are speaking up.',
    [_n('Outgoing', '📣'), _n('Quiet', '🤫'), _n('Selective', '🔐')],
  ),
  _t(
    'communication',
    'contact',
    'Contact list',
    '📇',
    _amber,
    'Who to message about what.',
    [
      _n('Plans', '📅'),
      _n('Feelings', '💗'),
      _n('Problems', '🛠️'),
      _n('News', '📰'),
    ],
  ),

  // Daily life
  _t(
    'daily',
    'routines',
    'Daily routines',
    '☀️',
    _amber,
    'Who handles each part of the day.',
    [
      _n('Morning', '🌅'),
      _n('Afternoon', '🌤️'),
      _n('Evening', '🌆'),
      _n('Night', '🌙'),
    ],
  ),
  _t('daily', 'chores', 'Chores', '🧹', _teal, 'Household jobs.', [
    _n('Cleaning', '🧽'),
    _n('Laundry', '🧺'),
    _n('Cooking', '🍳'),
    _n('Shopping', '🛒'),
    _n('Pets', '🐾'),
  ]),
  _t(
    'daily',
    'selfcare',
    'Self-care',
    '🛁',
    _rose,
    'Who reminds and helps with care.',
    [
      _n('Meals', '🍽️'),
      _n('Medication', '💊'),
      _n('Hygiene', '🪥'),
      _n('Sleep', '😴'),
      _n('Movement', '🚶'),
    ],
  ),
  _t(
    'daily',
    'work',
    'Work & school',
    '💼',
    _blue,
    'Members who handle jobs and classes.',
    [
      _n('Job', '💼', [_n('Meetings', '🗓️'), _n('Focus work', '🎯')]),
      _n('School', '🎓'),
      _n('Volunteering', '🤝'),
    ],
  ),
  _t(
    'daily',
    'health',
    'Health',
    '🩺',
    _green,
    'Appointments and health tasks.',
    [_n('Doctor visits', '🩺'), _n('Therapy', '🛋️'), _n('Pharmacy', '💊')],
  ),
  _t('daily', 'money', 'Money', '💰', _slate, 'Who manages money.', [
    _n('Budgeting', '📊'),
    _n('Bills', '🧾'),
    _n('Should not spend', '🚫'),
  ]),
  _t(
    'daily',
    'food',
    'Food',
    '🍕',
    _coral,
    'Favourite foods and dietary needs.',
    [
      _n('Sweet tooth', '🍰'),
      _n('Savoury', '🍕'),
      _n('Picky eaters', '🥦'),
      _n('Allergies & diets', '⚠️'),
    ],
    rule: ('favFoods', ''),
  ),

  // Organization
  _t(
    'organization',
    'favourites',
    'Favourites',
    '⭐',
    _amber,
    'A quick-access group for anyone you want close.',
    [_n('Starred', '⭐'), _n('Recently active', '🕒')],
  ),
  _t(
    'organization',
    'status',
    'Profile status',
    '📝',
    _slate,
    'Track how complete member profiles are.',
    [_n('Complete', '✅'), _n('In progress', '🛠️'), _n('Needs info', '❔')],
  ),
  _t(
    'organization',
    'new',
    'New members',
    '🆕',
    _green,
    'Settle in members who just arrived.',
    [_n('Just met', '👋'), _n('Getting to know', '🔎'), _n('Settled', '🏡')],
  ),
  _t(
    'organization',
    'projects',
    'Projects',
    '📂',
    _blue,
    'Members working on shared projects.',
    [_n('Project A', '🅰️'), _n('Project B', '🅱️'), _n('Ideas', '💡')],
  ),
  _t(
    'organization',
    'privacy',
    'Privacy levels',
    '🔒',
    _plum,
    'Who is shared with whom.',
    [_n('Public', '🌐'), _n('Friends only', '👥'), _n('Private', '🔒')],
  ),
  _t(
    'organization',
    'review',
    'To review',
    '📋',
    _coral,
    'A holding area for members to sort later.',
    [_n('Sort later', '📥'), _n('Duplicates', '🔁'), _n('Archive soon', '🗄️')],
  ),
  _t(
    'organization',
    'colours',
    'Colour coding',
    '🌈',
    _lav,
    'Simple colour labels you define.',
    [
      _n('Red', '🔴'),
      _n('Yellow', '🟡'),
      _n('Green', '🟢'),
      _n('Blue', '🔵'),
      _n('Purple', '🟣'),
    ],
  ),

  // Personal preferences
  _t(
    'preferences',
    'sensory',
    'Sensory needs',
    '👂',
    _teal,
    'Sensory likes and dislikes.',
    [
      _n('Sound sensitive', '🔇'),
      _n('Light sensitive', '🕶️'),
      _n('Touch sensitive', '✋'),
      _n('Seeks stimulation', '🎢'),
    ],
  ),
  _t(
    'preferences',
    'comfort',
    'Comfort items',
    '🧸',
    _rose,
    'What helps members feel safe.',
    [
      _n('Plushies', '🧸'),
      _n('Blankets', '🛏️'),
      _n('Music', '🎵'),
      _n('Grounding objects', '🪨'),
    ],
  ),
  _t(
    'preferences',
    'boundaries',
    'Boundaries',
    '🚧',
    _coral,
    'Members with similar boundaries.',
    [_n('No touch', '✋'), _n('No nicknames', '📛'), _n('Ask first', '❓')],
  ),
  _t(
    'preferences',
    'likes',
    'Likes',
    '💛',
    _amber,
    'Things members enjoy.',
    [
      _n('Animals', '🐾'),
      _n('Nature', '🌿'),
      _n('Sweets', '🍬'),
      _n('Stories', '📖'),
    ],
    rule: ('likes', ''),
  ),
  _t(
    'preferences',
    'dislikes',
    'Dislikes',
    '🙅',
    _slate,
    'Things members avoid.',
    [_n('Loud places', '🔊'), _n('Crowds', '👥'), _n('Certain foods', '🥦')],
  ),
  _t(
    'preferences',
    'drinks',
    'Drinks',
    '☕',
    _coral,
    'Coffee, tea or something else.',
    [_n('Coffee', '☕'), _n('Tea', '🍵'), _n('Juice', '🧃'), _n('Water', '💧')],
  ),
  _t(
    'preferences',
    'names',
    'How to address',
    '🙋',
    _lav,
    'Names, titles and terms members prefer.',
    [_n('First name', '📛'), _n('Nickname', '😊'), _n('Title', '🎖️')],
  ),

  // Custom
  _t(
    'custom',
    'blank',
    'Blank group',
    '📁',
    _lav,
    'One empty group to make your own.',
    [],
  ),
  _t(
    'custom',
    'twolevel',
    'Two-level folder',
    '🗂️',
    _slate,
    'A parent with three empty subgroups.',
    [_n('Subgroup 1', '1️⃣'), _n('Subgroup 2', '2️⃣'), _n('Subgroup 3', '3️⃣')],
  ),
  _t(
    'custom',
    'threelevel',
    'Three-level folder',
    '🗃️',
    _slate,
    'Nested folders two levels deep.',
    [
      _n('Section A', '🅰️', [_n('Part 1', '1️⃣'), _n('Part 2', '2️⃣')]),
      _n('Section B', '🅱️', [_n('Part 1', '1️⃣'), _n('Part 2', '2️⃣')]),
    ],
  ),
  _t(
    'custom',
    'yesno',
    'Yes / no / maybe',
    '✅',
    _green,
    'Three simple buckets.',
    [_n('Yes', '✅'), _n('No', '❌'), _n('Maybe', '🤔')],
  ),
  _t('custom', 'scale', 'Scale of five', '🔢', _blue, 'A five-step scale.', [
    _n('1', '1️⃣'),
    _n('2', '2️⃣'),
    _n('3', '3️⃣'),
    _n('4', '4️⃣'),
    _n('5', '5️⃣'),
  ]),
  _t('custom', 'kanban', 'Board columns', '📌', _amber, 'To do, doing, done.', [
    _n('To do', '📝'),
    _n('Doing', '🔨'),
    _n('Done', '✅'),
  ]),
];

// ── Library store (favourites + saved templates, synced) ──

class TemplateLibrary {
  const TemplateLibrary(this.record);
  final TrackerRecord? record;

  Set<String> get favourites => {
    for (final x in (record?.fields['favourites'] as List?) ?? const [])
      if (x is String) x,
  };

  List<GroupTemplate> get saved => [
    for (final x in (record?.fields['saved'] as List?) ?? const [])
      ?GroupTemplate.fromJson(x),
  ];

  List<GroupTemplate> get all => [...saved, ...builtinGroupTemplates];
}

final templateLibraryProvider = Provider<TemplateLibrary>((ref) {
  final rows =
      ref.watch(trackerKindProvider(TrackerKind.groupTemplates)).value ??
      const <TrackerRecord>[];
  final sorted = [...rows]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  return TemplateLibrary(sorted.firstOrNull);
});

class TemplateActions {
  TemplateActions(this.ref);
  final Ref ref;
  TrackerNotifier get _t => ref.read(trackerNotifierProvider.notifier);

  Future<void> _save(Map<String, Object?> changes) async {
    final rec = ref.read(templateLibraryProvider).record;
    if (rec == null) {
      await _t.create(kind: TrackerKind.groupTemplates, fields: changes);
    } else {
      await _t.save(rec.withFields(changes));
    }
  }

  Future<void> toggleFavourite(String id) {
    final f = ref.read(templateLibraryProvider).favourites;
    return _save({
      'favourites': (f.contains(id) ? (f..remove(id)) : (f..add(id))).toList(),
    });
  }

  Future<void> saveTemplate(GroupTemplate t) {
    final lib = ref.read(templateLibraryProvider);
    final list = [
      for (final s in lib.saved)
        if (s.id != t.id) s.toJson(),
      t.copyWith(saved: true).toJson(),
    ];
    return _save({'saved': list});
  }

  Future<void> deleteTemplate(String id) {
    final lib = ref.read(templateLibraryProvider);
    return _save({
      'saved': [
        for (final s in lib.saved)
          if (s.id != id) s.toJson(),
      ],
      'favourites': (lib.favourites..remove(id)).toList(),
    });
  }

  /// Copies a template into "My templates" so it can be changed.
  Future<GroupTemplate> duplicate(GroupTemplate t) async {
    final copy = t.copyWith(
      id: 'saved-${DateTime.now().microsecondsSinceEpoch}',
      name: '${t.name} (copy)',
      category: 'custom',
      saved: true,
    );
    await saveTemplate(copy);
    return copy;
  }

  /// Turns an existing group (and its subgroups) into a template.
  Future<GroupTemplate> saveGroupAsTemplate(String groupId) async {
    final tree = ref.read(groupTreeProvider);
    final groups = {
      for (final g
          in ref.read(allGroupsProvider).value ?? const <MemberGroup>[])
        g.id: g,
    };
    final g = groups[groupId]!;
    List<TemplateNode> nodes(String id) => [
      for (final c in tree[id] ?? const <MemberGroup>[])
        TemplateNode(c.name, c.emoji ?? '📁', nodes(c.id)),
    ];
    final meta = ref.read(groupMetaProvider(groupId));
    final t = GroupTemplate(
      id: 'saved-${DateTime.now().microsecondsSinceEpoch}',
      category: 'custom',
      name: g.name,
      emoji: g.emoji ?? '📁',
      description: g.description ?? '',
      accent: meta.accent ?? groupColorOf(g)?.toARGB32() ?? 0xFF8E7CC3,
      subgroups: nodes(groupId),
      rule: meta.rule == null ? null : (meta.rule!.field, meta.rule!.value),
      tags: meta.tags,
      saved: true,
    );
    await saveTemplate(t);
    return t;
  }

  /// Creates the template's groups under [parentId]; returns the new root id.
  /// [withRule] stores the template's suggested rule (still not applied).
  Future<String> install(
    GroupTemplate t, {
    String? parentId,
    bool withRule = false,
  }) async {
    final hub = ref.read(groupsHubActionsProvider);
    String hex(int c) =>
        (c & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();
    final rootId = await hub.createGroup(
      name: t.name,
      parentId: parentId,
      emoji: t.emoji,
      colorHex: hex(t.accent),
      description: t.description.isEmpty ? null : t.description,
    );
    await hub.saveMeta(rootId, {
      'accent': t.accent,
      'template': t.id,
      if (t.tags.isNotEmpty) 'tags': t.tags,
      if (withRule && t.rule != null && t.rule!.$2.trim().isNotEmpty)
        'rule': GroupRule(field: t.rule!.$1, value: t.rule!.$2).toJson(),
    });
    Future<void> add(List<TemplateNode> nodes, String parent) async {
      var i = 0;
      for (final n in nodes) {
        final id = await hub.createGroup(
          name: n.name,
          parentId: parent,
          emoji: n.emoji.isEmpty ? null : n.emoji,
          order: i++,
        );
        await hub.saveMeta(id, {'inherit': true});
        await add(n.children, id);
      }
    }

    await add(t.subgroups, rootId);
    return rootId;
  }

  /// JSON for sharing templates.
  String export(Iterable<GroupTemplate> ts) =>
      const JsonEncoder.withIndent('  ').convert({
        'prismGroupTemplates': 1,
        'templates': [for (final t in ts) t.toJson()],
      });

  /// Imports templates from JSON (a single template or an export file).
  /// Returns how many were added.
  Future<int> import(String raw) async {
    final j = jsonDecode(raw);
    final list = j is Map && j['templates'] is List
        ? j['templates'] as List
        : j is List
        ? j
        : [j];
    var n = 0;
    for (final x in list) {
      final t = GroupTemplate.fromJson(x);
      if (t == null) continue;
      await saveTemplate(
        t.copyWith(id: 'saved-${DateTime.now().microsecondsSinceEpoch}-$n'),
      );
      n++;
    }
    return n;
  }
}

final templateActionsProvider = Provider<TemplateActions>(TemplateActions.new);
