import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/domain/models/models.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_plus_data.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';

abstract final class ChatStudioKind {
  static const template = 'chatplus.tmpl';
}

/// Conversation types. A type adds suggested tools and a few defaults; it
/// never changes the chat layout, and changing it keeps every message.
enum ConvType {
  standard(
    Icons.chat_bubble_outline,
    'Standard Chat',
    'Chat estándar',
    'Regular messaging and attachments',
    'Mensajes y adjuntos de siempre',
    [],
  ),
  lounge(
    Icons.weekend_outlined,
    'Lounge',
    'Salón',
    'Casual talk and conversation starters',
    'Charla tranquila y temas para empezar',
    [
      'activity.starter',
      'activity.qotd',
      'activity.wyr',
      'card.mood',
      'expressions',
    ],
  ),
  planning(
    Icons.event_note_outlined,
    'Planning Room',
    'Sala de planificación',
    'Tasks, decisions, checklists and events',
    'Tareas, decisiones, listas y eventos',
    [
      'card.checklist',
      'card.decision',
      'card.event',
      'card.poll',
      'card.countdown',
      'sched.new',
    ],
  ),
  creative(
    Icons.brush_outlined,
    'Creative Studio',
    'Estudio creativo',
    'Writing, artwork, drafts and projects together',
    'Escritura, arte, borradores y proyectos en común',
    [
      'activity.story',
      'activity.poem',
      'activity.writing',
      'activity.character',
      'card.carousel',
    ],
  ),
  memory(
    Icons.photo_album_outlined,
    'Memory Room',
    'Sala de recuerdos',
    'Photos, memories and meaningful messages',
    'Fotos, recuerdos y mensajes importantes',
    ['card.memory', 'capsule', 'card.carousel', 'card.quote', 'card.compare'],
  ),
  announcement(
    Icons.campaign_outlined,
    'Announcement Room',
    'Sala de anuncios',
    'Important updates and pinned resources',
    'Avisos importantes y recursos fijados',
    ['card.announcement', 'card.event', 'card.countdown', 'handover'],
  ),
  study(
    Icons.school_outlined,
    'Study Room',
    'Sala de estudio',
    'Assignments, study materials and reminders',
    'Tareas, material de estudio y recordatorios',
    ['card.checklist', 'card.countdown', 'card.note', 'sched.new'],
  ),
  game(
    Icons.sports_esports_outlined,
    'Game Room',
    'Sala de juegos',
    'Trivia, word games and activities',
    'Trivia, juegos de palabras y actividades',
    ['activity.trivia', 'activity.wyr', 'activity.words', 'card.poll'],
  ),
  quiet(
    Icons.nightlight_outlined,
    'Quiet Room',
    'Sala tranquila',
    'Low-distraction messaging without motion',
    'Mensajes con pocas distracciones y sin movimiento',
    [],
  ),
  mailbox(
    Icons.markunread_mailbox_outlined,
    'Mailbox',
    'Buzón',
    'Letters and appreciation',
    'Cartas y agradecimientos',
    [
      'letter',
      'mailboxes',
      'activity.appreciation',
      'activity.compliment',
      'card.greeting',
    ],
  ),
  project(
    Icons.flag_outlined,
    'Project Room',
    'Sala de proyecto',
    'Milestones, resources and project notes',
    'Hitos, recursos y notas del proyecto',
    ['card.checklist', 'card.decision', 'card.note', 'card.countdown'],
  ),
  music(
    Icons.music_note_outlined,
    'Music Room',
    'Sala de música',
    'Music talk and sharing songs',
    'Hablar de música y compartir canciones',
    ['activity.music', 'card.poll', 'card.quote'],
  ),
  media(
    Icons.perm_media_outlined,
    'Media Room',
    'Sala multimedia',
    'Shared galleries and media',
    'Galerías y multimedia compartida',
    ['card.carousel', 'card.compare', 'card.memory'],
  ),
  journal(
    Icons.auto_stories_outlined,
    'Journal Room',
    'Sala de diario',
    'Reflections and journal-linked messages',
    'Reflexiones y mensajes enlazados al diario',
    ['card.mood', 'card.note', 'activity.writing'],
  ),
  ideas(
    Icons.lightbulb_outline,
    'Idea Board',
    'Tablero de ideas',
    'Brainstorming and organised suggestions',
    'Lluvia de ideas y sugerencias ordenadas',
    ['card.poll', 'card.decision', 'activity.bucket', 'card.note'],
  ),
  archive(
    Icons.inventory_2_outlined,
    'Archive Room',
    'Sala de archivo',
    'Preserved conversations and history',
    'Conversaciones guardadas e historia',
    ['card.memory', 'card.quote'],
  ),
  custom(
    Icons.tune,
    'Custom Room',
    'Sala personalizada',
    'Tools you choose yourself',
    'Herramientas que eliges tú',
    [],
  );

  const ConvType(
    this.icon,
    this.en,
    this.es,
    this.descEn,
    this.descEs,
    this.suggested,
  );
  final IconData icon;
  final String en;
  final String es;
  final String descEn;
  final String descEs;

  /// Tool ids offered first in this type's Tools menu.
  final List<String> suggested;

  static ConvType parse(Object? s) =>
      values.where((v) => v.name == s).firstOrNull ?? ConvType.standard;
}

/// Composer and message features a conversation can switch off. Each one
/// is enforced where it lives (composer buttons, message menus).
enum ConvFeature {
  threads('Threads', 'Hilos', Icons.forum_outlined),
  reminders('Message reminders', 'Recordatorios', Icons.alarm_outlined),
  voice('Voice messages', 'Mensajes de voz', Icons.mic_none),
  media('Media sharing', 'Compartir multimedia', Icons.attach_file),
  emoji('Emoji & stickers', 'Emojis y stickers', Icons.emoji_emotions_outlined),
  tools('Tools menu', 'Menú de herramientas', Icons.widgets_outlined);

  const ConvFeature(this.en, this.es, this.icon);
  final String en;
  final String es;
  final IconData icon;
}

/// The studio settings of one conversation, read from its extras record.
@immutable
class ConvStudio {
  const ConvStudio(this.f);
  final Map<String, dynamic> f;

  static ConvStudio of(ConversationExtras? c) =>
      ConvStudio(c?.record.fields ?? const {});

  String? _s(String k) {
    final v = f[k];
    return v is String && v.trim().isNotEmpty ? v : null;
  }

  List<String> _l(String k) => [
    if (f[k] is List)
      for (final e in f[k] as List)
        if (e != null) '$e',
  ];

  ConvType get type => ConvType.parse(f['type']);
  String? get description => _s('desc');
  String? get purpose => _s('purpose');
  String? get welcome => _s('welcome');
  String? get guidelines => _s('guidelines');
  int? get accent => (f['accent'] as num?)?.toInt();
  String? get cover => _s('cover');
  List<String> get shortcuts => _l('shortcuts');
  List<String> get toolOrder => _l('toolOrder');
  List<String> get groups => _l('groups');
  List<String> get subsystems => _l('subsystems');
  Set<ConvFeature> get off => {
    for (final n in _l('off'))
      if (ConvFeature.values.where((v) => v.name == n).firstOrNull
          case final v?)
        v,
  };
  bool allows(ConvFeature x) => !off.contains(x);
}

final convStudioProvider = Provider.family<ConvStudio, String>(
  (ref, id) => ConvStudio.of(ref.watch(conversationExtrasForProvider(id))),
);

// ── Templates ────────────────────────────────────────────────────────────────

/// Keys a template carries. Member, group and subsystem ids are left out of
/// exports because they only mean something on this device.
const templateConfigKeys = <String>{
  'type',
  'desc',
  'purpose',
  'welcome',
  'guidelines',
  'icon',
  'accent',
  'shortcuts',
  'toolsHidden',
  'toolOrder',
  'off',
  'look',
  'preset',
};
const _localKeys = <String>{'sender', 'groups', 'subsystems'};

/// Template categories.
const templateCategories = <(String, String, String)>[
  ('everyday', 'Everyday', 'Día a día'),
  ('organise', 'Organising', 'Organización'),
  ('creative', 'Creative', 'Creatividad'),
  ('care', 'Care & calm', 'Cuidado y calma'),
  ('fun', 'Fun', 'Diversión'),
  ('custom', 'My templates', 'Mis plantillas'),
];

@immutable
class ConvTemplate {
  const ConvTemplate({
    required this.id,
    required this.name,
    required this.category,
    required this.config,
    this.favorite = false,
    this.base,
    this.record,
  });
  final String id;
  final String name;
  final String category;
  final Map<String, dynamic> config;
  final bool favorite;

  /// The built-in template this one started from, for Reset.
  final String? base;
  final TrackerRecord? record;
  bool get builtIn => record == null;
  ConvType get type => ConvType.parse(config['type']);
}

Map<String, dynamic> _builtInConfig(ConvType t) => switch (t) {
  ConvType.lounge => {
    'type': 'lounge',
    'icon': '🛋️',
    'purpose': 'A relaxed place to talk about anything.',
    'welcome': 'Pull up a chair. No agenda here.',
    'preset': 'cozy',
  },
  ConvType.planning => {
    'type': 'planning',
    'icon': '🗓️',
    'purpose': 'Plans, decisions and shared tasks.',
    'guidelines':
        'Use a checklist for anything with steps.\nRecord decisions with a decision card.',
    'shortcuts': ['card.checklist', 'card.decision', 'card.event'],
  },
  ConvType.creative => {
    'type': 'creative',
    'icon': '🎨',
    'purpose': 'Writing, art and creative projects.',
    'welcome': 'Share works in progress — unfinished is welcome.',
    'preset': 'notebook',
  },
  ConvType.memory => {
    'type': 'memory',
    'icon': '📸',
    'purpose': 'Moments worth keeping.',
    'preset': 'spacious',
  },
  ConvType.announcement => {
    'type': 'announcement',
    'icon': '📣',
    'purpose': 'Important updates everyone should see.',
    'guidelines': 'Keep it short. Ask for acknowledgment when it matters.',
    'off': ['threads'],
  },
  ConvType.study => {
    'type': 'study',
    'icon': '📚',
    'purpose': 'Classes, assignments and studying.',
    'shortcuts': ['card.checklist', 'sched.new'],
  },
  ConvType.game => {
    'type': 'game',
    'icon': '🎲',
    'purpose': 'Games and activities, just for fun.',
  },
  ConvType.quiet => {
    'type': 'quiet',
    'icon': '🌙',
    'purpose': 'A calm space with less on screen.',
    'look': {'anim': false, 'showAvatars': false},
    'off': ['emoji'],
  },
  ConvType.mailbox => {
    'type': 'mailbox',
    'icon': '💌',
    'purpose': 'Letters and appreciation.',
    'preset': 'cottage',
  },
  ConvType.project => {
    'type': 'project',
    'icon': '🚩',
    'purpose': 'One project: milestones, resources and notes.',
  },
  ConvType.music => {
    'type': 'music',
    'icon': '🎵',
    'purpose': 'Music talk and song sharing.',
  },
  ConvType.media => {
    'type': 'media',
    'icon': '🖼️',
    'purpose': 'Shared photos, videos and galleries.',
  },
  ConvType.journal => {
    'type': 'journal',
    'icon': '📓',
    'purpose': 'Reflections, in our own words.',
    'preset': 'notebook',
  },
  ConvType.ideas => {
    'type': 'ideas',
    'icon': '💡',
    'purpose': 'Ideas first, sorting later.',
  },
  ConvType.archive => {
    'type': 'archive',
    'icon': '🗃️',
    'purpose': 'Kept for reference.',
    'off': ['voice'],
  },
  ConvType.standard => {'type': 'standard'},
  ConvType.custom => {'type': 'custom'},
};

String _categoryOf(ConvType t) => switch (t) {
  ConvType.planning ||
  ConvType.study ||
  ConvType.project ||
  ConvType.ideas ||
  ConvType.announcement => 'organise',
  ConvType.creative || ConvType.music || ConvType.media => 'creative',
  ConvType.quiet || ConvType.journal || ConvType.mailbox => 'care',
  ConvType.game || ConvType.lounge => 'fun',
  _ => 'everyday',
};

/// One built-in template per conversation type.
List<ConvTemplate> builtInTemplates({bool es = false}) => [
  for (final t in ConvType.values)
    ConvTemplate(
      id: 'builtin.${t.name}',
      name: es ? t.es : t.en,
      category: _categoryOf(t),
      config: _builtInConfig(t),
    ),
];

final convTemplatesProvider = Provider.family<List<ConvTemplate>, bool>((
  ref,
  es,
) {
  final rows =
      ref.watch(trackerKindProvider(ChatStudioKind.template)).value ?? const [];
  return [
    for (final r in rows)
      ConvTemplate(
        id: r.id,
        name: r.title,
        category: r.str('cat') ?? 'custom',
        config: _configOf(r),
        favorite: r.flag('fav'),
        base: r.str('base'),
        record: r,
      ),
    ...builtInTemplates(es: es),
  ];
});

Map<String, dynamic> _configOf(TrackerRecord r) {
  final c = r.fields['config'];
  return c is Map ? c.map((k, v) => MapEntry('$k', v)) : const {};
}

/// The config a conversation would save as a template.
Map<String, dynamic> conversationConfig(
  ConversationExtras? c, {
  bool includeLocal = false,
}) {
  final f = c?.record.fields ?? const <String, dynamic>{};
  return {
    for (final e in f.entries)
      if (templateConfigKeys.contains(e.key) ||
          (includeLocal && _localKeys.contains(e.key)))
        if (e.value != null) e.key: e.value,
  };
}

/// Keeps only known keys with the expected shapes, so an imported file
/// can't write anything else into a conversation.
Map<String, dynamic> sanitizeTemplateConfig(Map<String, dynamic> raw) {
  final out = <String, dynamic>{};
  for (final e in raw.entries) {
    final k = e.key, v = e.value;
    if (!templateConfigKeys.contains(k)) continue;
    switch (k) {
      case 'type':
        if (v is String && ConvType.values.any((t) => t.name == v)) out[k] = v;
      case 'accent':
        if (v is num) out[k] = v.toInt();
      case 'shortcuts' || 'toolsHidden' || 'toolOrder' || 'off':
        if (v is List) {
          out[k] = [
            for (final x in v)
              if (x is String && x.length < 64) x,
          ];
        }
      case 'look':
        if (v is Map) {
          out[k] = {
            for (final le in v.entries)
              if (le.value is num || le.value is bool || le.value is String)
                '${le.key}': le.value,
          };
        }
      default:
        if (v is String) out[k] = v.length > 4000 ? v.substring(0, 4000) : v;
    }
  }
  return out;
}

const templateFormat = 'prism.chat-template';

String exportTemplateJson(ConvTemplate t) =>
    const JsonEncoder.withIndent('  ').convert({
      'format': templateFormat,
      'v': 1,
      'name': t.name,
      'category': t.category,
      'config': sanitizeTemplateConfig(t.config),
    });

/// Parses an exported template. Throws [FormatException] for anything else.
({String name, String category, Map<String, dynamic> config}) parseTemplateJson(
  String json,
) {
  final o = jsonDecode(json);
  if (o is! Map || o['format'] != templateFormat || o['config'] is! Map) {
    throw const FormatException('Not a Prism conversation template');
  }
  if ((o['v'] as num? ?? 1) > 1) {
    throw const FormatException('Made with a newer Prism — update to import');
  }
  final cat = '${o['category'] ?? 'custom'}';
  return (
    name: '${o['name'] ?? 'Imported'}'.trim(),
    category: templateCategories.any((c) => c.$1 == cat) ? cat : 'custom',
    config: sanitizeTemplateConfig(
      (o['config'] as Map).map((k, v) => MapEntry('$k', v)),
    ),
  );
}

class ChatStudioActions {
  ChatStudioActions(this.ref);
  final Ref ref;
  TrackerNotifier get _t => ref.read(trackerNotifierProvider.notifier);
  ChatPlusActions get _c => ref.read(chatPlusActionsProvider);

  Future<void> setFields(String convId, Map<String, Object?> changes) => _c
      .editConversation(convId, (r) => r.withFields({...r.fields, ...changes}));

  /// Changes the type. Messages are untouched.
  Future<void> setType(String convId, ConvType t) =>
      setFields(convId, {'type': t.name});

  Future<void> setFeature(String convId, ConvFeature x, bool on) async {
    final s = ref.read(convStudioProvider(convId));
    final off = {...s.off};
    on ? off.remove(x) : off.add(x);
    await setFields(convId, {
      'off': [for (final o in off) o.name],
    });
  }

  /// Writes a template's settings into a conversation. Messages,
  /// participants and attachments are never touched. With [replace], keys
  /// the template doesn't set are cleared back to defaults.
  Future<void> apply(
    String convId,
    Map<String, dynamic> config, {
    bool replace = true,
  }) => _c.editConversation(convId, (r) {
    final next = {...r.fields};
    if (replace) {
      for (final k in templateConfigKeys) {
        next.remove(k);
      }
    }
    next.addAll(sanitizeTemplateConfig(config));
    for (final k in _localKeys) {
      if (config[k] != null) next[k] = config[k];
    }
    next['tmplAt'] = DateTime.now().toIso8601String();
    return r.withFields(next);
  });

  Future<TrackerRecord> saveTemplate({
    required String name,
    required String category,
    required Map<String, dynamic> config,
    String? base,
  }) => _t.create(
    kind: ChatStudioKind.template,
    title: name.trim().isEmpty ? 'Template' : name.trim(),
    fields: {'cat': category, 'config': config, 'base': ?base},
  );

  Future<TrackerRecord> duplicate(ConvTemplate t, {required String name}) =>
      saveTemplate(
        name: name,
        category: t.builtIn ? 'custom' : t.category,
        config: t.config,
        base: t.builtIn ? t.id : t.base,
      );

  Future<void> rename(ConvTemplate t, String name) =>
      _t.save(t.record!.copyWith(title: name.trim()));

  Future<void> setCategory(ConvTemplate t, String cat) =>
      _t.save(t.record!.withFields({...t.record!.fields, 'cat': cat}));

  Future<void> setFavorite(ConvTemplate t, bool v) =>
      _t.save(t.record!.withFields({...t.record!.fields, 'fav': v}));

  Future<void> updateConfig(ConvTemplate t, Map<String, dynamic> config) =>
      _t.save(t.record!.withFields({...t.record!.fields, 'config': config}));

  /// Restores a custom template to the built-in it came from, or to a
  /// plain Standard Chat when it was made from scratch.
  Future<void> reset(ConvTemplate t) {
    final base = builtInTemplates().where((b) => b.id == t.base).firstOrNull;
    return updateConfig(t, base?.config ?? const {'type': 'standard'});
  }

  Future<void> delete(ConvTemplate t) => _t.delete(t.id, children: false);

  Future<TrackerRecord> importJson(String json) {
    final p = parseTemplateJson(json);
    return saveTemplate(
      name: p.name.isEmpty ? 'Imported' : p.name,
      category: p.category,
      config: p.config,
    );
  }
}

final chatStudioActionsProvider = Provider<ChatStudioActions>(
  ChatStudioActions.new,
);
