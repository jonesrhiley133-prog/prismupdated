import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import 'package:prism_plurality/core/mutations/mutation_result.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/poll.dart';
import 'package:prism_plurality/domain/models/poll_option.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/fronting_roles/roles_data.dart';
import 'package:prism_plurality/features/members/providers/member_groups_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/polls/hub/poll_model.dart';
import 'package:prism_plurality/features/polls/hub/poll_templates.dart';
import 'package:prism_plurality/features/polls/models/cast_poll_vote_command.dart';
import 'package:prism_plurality/features/polls/providers/poll_providers.dart';
import 'package:prism_plurality/features/polls/services/poll_mutation_service.dart';
import 'package:prism_plurality/features/subsystems/hub/subsystem_data.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

// ─────────────────────────────── Providers ──────────────────────────────────

/// Every live poll with options and votes.
final pollsFullProvider = StreamProvider<List<Poll>>((ref) {
  return ref.watch(pollMutationServiceProvider).watchAllPollsFull();
});

/// Poll-related tracker records, grouped by kind.
final pollRecordsProvider = Provider<Map<String, List<TrackerRecord>>>((ref) {
  final all = ref.watch(trackerRecordsProvider).value ?? const <TrackerRecord>[];
  final out = {for (final k in PollKind.all) k: <TrackerRecord>[]};
  for (final r in all) {
    out[r.kind]?.add(r);
  }
  return out;
});

final pollSettingsProvider = Provider<PollSettings>((ref) {
  final list = ref.watch(pollRecordsProvider)[PollKind.settings]!;
  return PollSettings(list.isEmpty ? null : list.first);
});

final pollCommentsProvider = Provider<List<TrackerRecord>>(
  (ref) => ref.watch(pollRecordsProvider)[PollKind.comment]!,
);

final pollCollectionsProvider = Provider<List<TrackerRecord>>((ref) {
  final l = [...ref.watch(pollRecordsProvider)[PollKind.collection]!]
    ..sort((a, b) {
      final c = a.sortOrder.compareTo(b.sortOrder);
      return c != 0 ? c : a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
  return l;
});

final pollDraftsProvider = Provider<List<TrackerRecord>>((ref) {
  return [...ref.watch(pollRecordsProvider)[PollKind.draft]!]
    ..sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
});

final pollUserTemplatesProvider = Provider<List<TrackerRecord>>((ref) {
  return [...ref.watch(pollRecordsProvider)[PollKind.template]!]
    ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
});

final pollCategoryListProvider = Provider<List<PollCategory>>((ref) {
  return pollCategories(
    ref.watch(pollRecordsProvider)[PollKind.category]!,
    ref.watch(pollSettingsProvider),
  );
});

/// Ticks once a minute so countdowns and statuses stay current.
final pollNowProvider = StreamProvider<DateTime>((ref) async* {
  yield DateTime.now();
  while (true) {
    await Future<void>.delayed(const Duration(minutes: 1));
    yield DateTime.now();
  }
});

DateTime pollNow(WidgetRef ref) => ref.watch(pollNowProvider).value ?? DateTime.now();

/// All polls ready for display.
final pollViewsProvider = Provider<List<PollView>>((ref) {
  final polls = ref.watch(pollsFullProvider).value ?? const <Poll>[];
  final recs = ref.watch(pollRecordsProvider);
  final metas = {
    for (final r in recs[PollKind.meta]!)
      if (r.parentId != null) r.parentId!: r,
  };
  final counts = <String, int>{};
  final last = <String, DateTime>{};
  for (final c in recs[PollKind.comment]!) {
    final p = c.parentId;
    if (p == null) continue;
    counts[p] = (counts[p] ?? 0) + 1;
    if (last[p] == null || c.createdAt.isAfter(last[p]!)) last[p] = c.createdAt;
  }
  return [
    for (final p in polls)
      if (metas[p.id]?.fields['trashedAt'] == null)
        PollView(p, metas[p.id], commentCount: counts[p.id] ?? 0, lastCommentAt: last[p.id]),
  ];
});

/// Polls moved to the trash (restorable until emptied).
final pollTrashProvider = Provider<List<PollView>>((ref) {
  final polls = ref.watch(pollsFullProvider).value ?? const <Poll>[];
  final metas = {
    for (final r in ref.watch(pollRecordsProvider)[PollKind.meta]!)
      if (r.parentId != null) r.parentId!: r,
  };
  return [
    for (final p in polls)
      if (metas[p.id]?.fields['trashedAt'] != null) PollView(p, metas[p.id]),
  ];
});

final pollViewProvider = Provider.family<PollView?, String>(
  (ref, id) => ref.watch(pollViewsProvider).where((p) => p.id == id).firstOrNull,
);

final pollsLoadingProvider = Provider<bool>((ref) => ref.watch(pollsFullProvider).isLoading);

/// Visible, active members (the people who can vote).
final pollMembersProvider = Provider<List<Member>>(
  (ref) => ref.watch(userVisibleMemberListProvider).value ?? const <Member>[],
);

final pollMemberMapProvider = Provider<Map<String, Member>>((ref) {
  final all = ref.watch(userVisibleAllMemberListProvider).value ?? const <Member>[];
  return {for (final m in all) m.id: m};
});

/// Member id → the name to show, following the display-name preference.
final pollNamesProvider = Provider<Map<String, String>>((ref) {
  final prefer = ref.watch(memberNamePreferDisplayProvider);
  return {for (final m in ref.watch(pollMemberMapProvider).values) m.id: m.effectiveName(preferDisplayName: prefer)};
});

/// The name to show for [m], following the display-name preference.
String pollMemberName(WidgetRef ref, Member m) => m.effectiveName(preferDisplayName: ref.read(memberNamePreferDisplayProvider));

final audienceContextProvider = Provider<AudienceContext>((ref) {
  final members = ref.watch(pollMembersProvider);
  final groups = ref.watch(allGroupsProvider).value ?? const [];
  final subs = ref.watch(subMembershipsProvider);
  final roles = ref.watch(currentRolesProvider);
  final roleMembers = <String, Set<String>>{};
  for (final r in roles) {
    (roleMembers[r.statusId] ??= {}).add(r.memberId);
  }
  final subMembers = <String, Set<String>>{};
  for (final s in subs) {
    (subMembers[s.subsystemId] ??= {}).add(s.memberId);
    for (final role in s.roles) {
      (roleMembers['sub:$role'] ??= {}).add(s.memberId);
    }
  }
  return AudienceContext(
    memberIds: {for (final m in members) m.id},
    groupMembers: {for (final g in groups) g.id: ref.watch(transitiveGroupMemberIdsProvider(g.id))},
    subsystemMembers: subMembers,
    roleMembers: roleMembers,
  );
});

/// Who is voting right now: the picked identity, else the primary fronter,
/// else whoever is fronting, else the first member. Switching front never
/// casts or changes a vote by itself.
final pollIdentityProvider = Provider<String?>((ref) {
  final members = ref.watch(pollMembersProvider);
  final ids = {for (final m in members) m.id};
  final picked = ref.watch(votingAsProvider);
  if (picked != null && ids.contains(picked)) return picked;
  final primary = ref.watch(primaryFronterIdProvider);
  if (primary != null && ids.contains(primary)) return primary;
  final fronter = ref.watch(activeSessionProvider).value?.memberId;
  if (fronter != null && ids.contains(fronter)) return fronter;
  return members.firstOrNull?.id;
});

/// Keys [member] may have voted under in [p] (plain and, when allowed,
/// anonymous).
Set<String> memberKeys(PollView p, String member) => {
  voterKey(p, member),
  if (p.meta.optionalAnonymity) hashedVoterKey(p.id, member),
};

bool memberHasVoted(PollView p, String? member) =>
    member != null && memberKeys(p, member).any(p.hasVoted);

List<PollVoteRef> memberVotes(PollView p, String member) {
  final keys = memberKeys(p, member);
  return [
    for (final o in p.options)
      for (final v in o.votes)
        if (keys.contains(v.memberId)) PollVoteRef(o, v.id, v.responseText),
  ];
}

class PollVoteRef {
  const PollVoteRef(this.option, this.voteId, this.response);
  final PollOption option;
  final String voteId;
  final String? response;
}

/// Whether results may be shown to [member] right now.
bool canSeeResults(PollView p, String? member, DateTime now) {
  switch (p.meta.results) {
    case ResultsVisibility.afterClose:
      return p.isFinished(now);
    case ResultsVisibility.afterVote:
      return p.isFinished(now) || memberHasVoted(p, member);
    default:
      return true;
  }
}

// ─────────────────────────────── Poll spec ──────────────────────────────────

/// An editable option in the studio.
class OptionSpec {
  OptionSpec(
    this.text, {
    this.id,
    this.color,
    this.emoji,
    this.image,
    this.description,
    this.member,
    this.attachment,
    List<String>? choices,
    this.abstain = false,
  }) : choices = choices ?? [];

  String? id;
  String text;
  String? color;
  String? emoji;
  String? image;
  String? description;
  String? member;
  String? attachment;
  List<String> choices;
  bool abstain;

  OptionExtra get extra => OptionExtra(
    emoji: emoji,
    image: image,
    description: description,
    member: member,
    attachment: attachment,
    choices: choices,
    abstain: abstain,
  );

  OptionSpec copy() => OptionSpec(
    text,
    color: color,
    emoji: emoji,
    image: image,
    description: description,
    member: member,
    attachment: attachment,
    choices: [...choices],
    abstain: abstain,
  );

  Map<String, Object?> toJson() => {
    't': text,
    if (color != null) 'c': color,
    ...extra.toJson(),
  };

  factory OptionSpec.fromJson(Map<String, dynamic> j) {
    final e = OptionExtra.fromJson(j);
    return OptionSpec(
      '${j['t'] ?? ''}',
      color: j['c'] as String?,
      emoji: e.emoji,
      image: e.image,
      description: e.description,
      member: e.member,
      attachment: e.attachment,
      choices: [...e.choices],
      abstain: e.abstain,
    );
  }
}

/// Everything needed to publish, save as a draft or reuse as a template.
class PollSpec {
  PollSpec({
    this.title = '',
    this.description = '',
    this.format = PollFormats.single,
    this.category,
    List<String>? tags,
    this.cover,
    List<String>? attachments,
    this.creator,
    List<OptionSpec>? options,
    Map<String, Object?>? config,
    Map<String, Object?>? rules,
    this.opensAt,
    this.closesAt,
    this.repeat,
    this.audience = AudienceMode.all,
    List<String>? audienceIds,
    List<String>? collections,
    List<String>? related,
    this.followUpOf,
  }) : tags = tags ?? [],
       attachments = attachments ?? [],
       options = options ?? [],
       config = config ?? {},
       rules = rules ?? {},
       audienceIds = audienceIds ?? [],
       collections = collections ?? [],
       related = related ?? [];

  String title;
  String description;
  String format;
  String? category;
  List<String> tags;
  String? cover;
  List<String> attachments;
  String? creator;
  List<OptionSpec> options;
  Map<String, Object?> config;
  Map<String, Object?> rules;
  DateTime? opensAt;
  DateTime? closesAt;
  String? repeat;
  String audience;
  List<String> audienceIds;
  List<String> collections;
  List<String> related;
  String? followUpOf;

  PollFormat get spec => PollFormats.of(format);
  bool rule(String k, [bool fallback = false]) => rules[k] is bool ? rules[k] as bool : fallback;
  bool get anonymous => rule('anonymous') || format == PollFormats.feedback;
  bool get multiple => rule('multiple', spec.multi);

  Map<String, Object?> toJson() => {
    'title': title,
    'description': description,
    'format': format,
    'category': category,
    'tags': tags,
    'cover': cover,
    'attachments': attachments,
    'creator': creator,
    'options': [for (final o in options) o.toJson()],
    'config': config,
    'rules': rules,
    'opensAt': opensAt?.toIso8601String(),
    'closesAt': closesAt?.toIso8601String(),
    'repeat': repeat,
    'audience': audience,
    'audienceIds': audienceIds,
    'collections': collections,
    'related': related,
    'followUpOf': followUpOf,
  };

  factory PollSpec.fromJson(Map<String, dynamic> j) => PollSpec(
    title: '${j['title'] ?? ''}',
    description: '${j['description'] ?? ''}',
    format: normalizeFormat(j['format'] as String?),
    category: j['category'] as String?,
    tags: [for (final t in (j['tags'] as List? ?? const [])) '$t'],
    cover: j['cover'] as String?,
    attachments: [for (final t in (j['attachments'] as List? ?? const [])) '$t'],
    creator: j['creator'] as String?,
    options: [
      for (final o in (j['options'] as List? ?? const []))
        if (o is Map) OptionSpec.fromJson(Map<String, dynamic>.from(o)),
    ],
    config: Map<String, Object?>.from(j['config'] as Map? ?? const {}),
    rules: Map<String, Object?>.from(j['rules'] as Map? ?? const {}),
    opensAt: DateTime.tryParse('${j['opensAt'] ?? ''}'),
    closesAt: DateTime.tryParse('${j['closesAt'] ?? ''}'),
    repeat: j['repeat'] as String?,
    audience: '${j['audience'] ?? AudienceMode.all}',
    audienceIds: [for (final t in (j['audienceIds'] as List? ?? const [])) '$t'],
    collections: [for (final t in (j['collections'] as List? ?? const [])) '$t'],
    related: [for (final t in (j['related'] as List? ?? const [])) '$t'],
    followUpOf: j['followUpOf'] as String?,
  );

  /// Builds a spec from a built-in template in the current language.
  factory PollSpec.fromTemplate(PollTemplate t, {required bool spanish}) {
    final choices = t.config['choices'] as List?;
    return PollSpec(
      title: spanish ? t.es : t.en,
      description: (spanish ? t.descEs : t.descEn) ?? '',
      format: t.format,
      category: t.category,
      options: [
        for (final (i, o) in t.options.indexed)
          OptionSpec(
            spanish ? o.$2 : o.$1,
            choices: choices != null && i < choices.length ? [for (final c in choices[i] as List) '$c'] : null,
            abstain: o.$1 == 'Abstain',
          ),
      ],
      config: {
        for (final e in t.config.entries)
          if (e.key != 'choices') e.key: e.value,
      },
      rules: {...t.rules},
    );
  }

  /// Copies an existing poll (for duplicating, editing, templates).
  factory PollSpec.fromPoll(PollView p) {
    final m = p.meta;
    final rules = <String, Object?>{
      'anonymous': p.isAnonymous,
      'multiple': p.multi,
      'results': m.results,
      'allowChange': m.allowChange,
      'allowWithdraw': m.allowWithdraw,
      'reason': m.reason,
      'quorum': m.quorum,
      'threshold': m.threshold,
      'tie': m.tie,
      'minSelect': m.minSelect,
      'maxSelect': m.maxSelect,
      'randomize': m.randomize,
      'allowSuggest': m.allowSuggestions,
      'closeAfter': m.closeAfter,
      'closeWhenAll': m.closeWhenAll,
      'optionalAnon': m.optionalAnonymity,
      'discussion': m.discussion,
      'lockOnClose': m.lockOnClose,
      'anonComments': m.anonComments,
      'commentAccess': m.commentAccess,
      'allowOther': p.options.any((o) => o.isOtherOption),
      'allowAbstain': p.abstainOption != null,
    }..removeWhere((k, v) => v == null);
    final cfg = Map<String, Object?>.from(m.config);
    if (p.format == PollFormats.scale) {
      cfg['min'] ??= m.integer('scaleMin');
      cfg['max'] ??= m.integer('scaleMax');
    }
    return PollSpec(
      title: p.title,
      description: p.description ?? '',
      format: p.format,
      category: m.category,
      tags: m.tags,
      cover: m.cover,
      attachments: m.attachments,
      creator: m.creator,
      options: [
        for (final o in p.choices)
          if (!o.isOtherOption && !m.option(o.id).abstain)
            () {
              final e = m.option(o.id);
              return OptionSpec(
                o.text,
                id: o.id,
                color: o.colorHex,
                emoji: e.emoji,
                image: e.image,
                description: e.description,
                member: e.member,
                attachment: e.attachment,
                choices: [...e.choices],
              );
            }(),
      ],
      config: cfg,
      rules: rules,
      opensAt: m.opensAt,
      closesAt: p.closesAt,
      repeat: m.repeat,
      audience: m.audienceMode,
      audienceIds: m.audienceIds,
      collections: m.collections,
      related: m.related,
    );
  }

  /// Option texts that would be created, in order (for fixed formats this
  /// fills in the preset levels).
  List<OptionSpec> resolvedOptions({required bool spanish}) {
    switch (format) {
      case PollFormats.quick:
        if (options.isNotEmpty) return options;
        final set = (config['quick'] as List?)?.map((e) => '$e').toList() ?? const ['yes', 'no', 'maybe'];
        return [
          for (final q in quickLevels)
            if (set.contains(q.$1)) OptionSpec(spanish ? q.$3 : q.$2, abstain: q.$1 == 'abstain'),
        ];
      case PollFormats.agreement:
        return options.isNotEmpty ? options : [for (final a in agreementLevels) OptionSpec(spanish ? a.$2 : a.$1)];
      case PollFormats.consensus:
        return [for (final c in consensusLevels) OptionSpec(spanish ? c.$2 : c.$1)];
      case PollFormats.emoji:
        return options.isNotEmpty ? options : [for (final e in defaultEmojiScale) OptionSpec(e, emoji: e)];
      case PollFormats.scale:
        final lo = (config['min'] as num?)?.toInt() ?? 1;
        final hi = (config['max'] as num?)?.toInt() ?? 5;
        return [for (var v = lo; v <= hi; v++) OptionSpec('$v')];
      case PollFormats.open:
      case PollFormats.feedback:
      case PollFormats.slider:
      case PollFormats.questionnaire:
        return [OptionSpec('Response')];
      default:
        return [for (final o in options) if (o.text.trim().isNotEmpty) o];
    }
  }

  /// A reason the spec can't be published yet, or null.
  String? problem(BuildContext context) {
    if (title.trim().isEmpty) return tr(context, 'Give the poll a question.', 'Escribe la pregunta.');
    final opts = resolvedOptions(spanish: false);
    final needs = switch (format) {
      PollFormats.open || PollFormats.feedback || PollFormats.slider || PollFormats.questionnaire || PollFormats.suggestion => 0,
      PollFormats.thisOrThat => 2,
      PollFormats.tournament => 2,
      PollFormats.quick || PollFormats.agreement || PollFormats.consensus || PollFormats.emoji || PollFormats.scale => 2,
      _ => format == PollFormats.matrix || format == PollFormats.preference ? 1 : 2,
    };
    if (format == PollFormats.thisOrThat && opts.length != 2) {
      return tr(context, 'This-or-that polls need exactly two options.', 'Esto o aquello necesita exactamente dos opciones.');
    }
    if (opts.length < needs) return tr(context, 'Add at least $needs options.', 'Añade al menos $needs opciones.');
    if (format == PollFormats.questionnaire && ((config['questions'] as List?)?.isEmpty ?? true)) {
      return tr(context, 'Add at least one question.', 'Añade al menos una pregunta.');
    }
    if (format == PollFormats.matrix && ((config['columns'] as List?)?.length ?? 0) < 2) {
      return tr(context, 'Add at least two answer columns.', 'Añade al menos dos columnas de respuesta.');
    }
    if (format == PollFormats.preference && opts.any((o) => o.choices.length < 2)) {
      return tr(context, 'Each category needs at least two choices.', 'Cada categoría necesita al menos dos opciones.');
    }
    if (format == PollFormats.slider) {
      final lo = (config['min'] as num?) ?? 0;
      final hi = (config['max'] as num?) ?? 10;
      if (hi <= lo) return tr(context, 'The slider’s maximum must be above its minimum.', 'El máximo debe ser mayor que el mínimo.');
    }
    if (format == PollFormats.scale) {
      final lo = (config['min'] as num?) ?? 1;
      final hi = (config['max'] as num?) ?? 5;
      if (hi <= lo || hi - lo > 20) return tr(context, 'Use a scale of 2–21 points.', 'Usa una escala de 2 a 21 puntos.');
    }
    if (closesAt != null && opensAt != null && !closesAt!.isAfter(opensAt!)) {
      return tr(context, 'The poll must close after it opens.', 'La encuesta debe cerrar después de abrir.');
    }
    final min = (rules['minSelect'] as num?)?.toInt();
    final max = (rules['maxSelect'] as num?)?.toInt();
    if (min != null && max != null && min > max) {
      return tr(context, 'Minimum selections can’t be above the maximum.', 'El mínimo no puede superar el máximo.');
    }
    return null;
  }
}

// ─────────────────────────────── Actions ────────────────────────────────────

class PollActions {
  PollActions(this.ref);
  final Ref ref;
  static const _uuid = Uuid();

  TrackerNotifier get _t => ref.read(trackerNotifierProvider.notifier);
  PollMutationService get _svc => ref.read(pollMutationServiceProvider);

  Future<T> _unwrap<T>(Future<MutationResult<T>> f) async {
    final r = await f;
    return r.when(success: (d) => d, failure: (e) => throw e);
  }

  PollView? _view(String id) => ref.read(pollViewProvider(id));

  // ── Meta ──

  Future<void> updateMeta(String pollId, Map<String, Object?> changes) async {
    final rec = ref
        .read(pollRecordsProvider)[PollKind.meta]!
        .where((r) => r.parentId == pollId)
        .firstOrNull;
    if (rec == null) {
      await _t.create(kind: PollKind.meta, parentId: pollId, fields: {
        for (final e in changes.entries)
          if (e.value != null) e.key: e.value,
      });
    } else {
      await _t.save(rec.withFields(changes));
    }
  }

  Map<String, Object?> _metaFields(PollSpec s, Map<String, OptionExtra> extras) {
    final r = s.rules;
    return {
      'type': s.format,
      'category': s.category,
      'tags': s.tags.isEmpty ? null : s.tags,
      'cover': s.cover,
      'attachments': s.attachments.isEmpty ? null : s.attachments,
      'creator': s.creator,
      'collections': s.collections.isEmpty ? null : s.collections,
      'related': s.related.isEmpty ? null : s.related,
      'followUpOf': s.followUpOf,
      'opensAt': s.opensAt?.toUtc().toIso8601String(),
      'repeat': s.repeat,
      'results': r['results'] ?? ResultsVisibility.always,
      'allowChange': r['allowChange'] ?? true,
      'allowWithdraw': r['allowWithdraw'] ?? true,
      'reason': r['reason'],
      'quorum': r['quorum'],
      'threshold': r['threshold'],
      'tie': r['tie'],
      'minSelect': r['minSelect'],
      'maxSelect': r['maxSelect'],
      'randomize': r['randomize'],
      'allowSuggest': s.format == PollFormats.suggestion ? true : r['allowSuggest'],
      'closeAfter': r['closeAfter'],
      'closeWhenAll': r['closeWhenAll'],
      'hashVoters': s.anonymous ? true : null,
      'optionalAnon': r['optionalAnon'],
      'discussion': r['discussion'] ?? true,
      'lockOnClose': r['lockOnClose'],
      'anonComments': s.anonymous ? true : r['anonComments'],
      'commentAccess': r['commentAccess'],
      'audience': s.audience == AudienceMode.all ? null : s.audience,
      'audienceIds': s.audience == AudienceMode.all || s.audienceIds.isEmpty ? null : s.audienceIds,
      'config': s.config.isEmpty ? null : s.config,
      if (s.format == PollFormats.scale) 'scaleMin': (s.config['min'] as num?)?.toInt() ?? 1,
      if (s.format == PollFormats.scale) 'scaleMax': (s.config['max'] as num?)?.toInt() ?? 5,
      'opts': extras.isEmpty ? null : {for (final e in extras.entries) e.key: e.value.toJson()},
    }..removeWhere((k, v) => v == null || v == false);
  }

  // ── Publishing ──

  /// Publishes [s] as a new poll and returns its id.
  Future<String> publish(PollSpec s, {required bool spanish, String? draftId}) async {
    var opts = s.resolvedOptions(spanish: spanish);
    if (s.format != PollFormats.consensus && s.rule('allowAbstain') && !opts.any((o) => o.abstain)) {
      opts = [...opts, OptionSpec(spanish ? 'Abstención' : 'Abstain', abstain: true)];
    }
    final ids = [for (var i = 0; i < opts.length; i++) _uuid.v4()];
    final pollId = _uuid.v4();
    final perOption = s.spec.engine == PollEngine.perOption || s.spec.engine == PollEngine.tournament;
    final poll = await _unwrap<Poll>(_svc.createPoll(
      question: s.title.trim(),
      description: s.description.trim().isEmpty ? null : s.description.trim(),
      optionTexts: [for (final o in opts) o.text.trim()],
      optionColorHexes: [for (final o in opts) o.color],
      isAnonymous: s.anonymous,
      allowsMultipleVotes: perOption || (s.spec.engine == PollEngine.choice && s.multiple),
      expiresAt: s.closesAt,
      addOtherOption: s.spec.engine == PollEngine.choice && s.rule('allowOther'),
      pollId: pollId,
      createdAt: DateTime.now(),
      optionIds: ids,
      otherOptionId: _uuid.v4(),
    ));
    final extras = <String, OptionExtra>{
      for (final (i, o) in opts.indexed)
        if (!o.extra.isEmpty) ids[i]: o.extra,
    };
    await _t.create(kind: PollKind.meta, parentId: poll.id, title: s.format, fields: _metaFields(s, extras));
    if (draftId != null) await _t.delete(draftId);
    return poll.id;
  }

  Future<String> saveDraft(PollSpec s, {String? draftId}) async {
    final fields = {'spec': jsonEncode(s.toJson())};
    if (draftId != null) {
      final rec = ref.read(pollDraftsProvider).where((r) => r.id == draftId).firstOrNull;
      if (rec != null) {
        await _t.save(rec.copyWith(title: s.title).withFields(fields));
        return draftId;
      }
    }
    final r = await _t.create(kind: PollKind.draft, title: s.title, fields: fields);
    return r.id;
  }

  Future<void> saveTemplate(PollSpec s, {String? name, String? group}) async {
    await _t.create(
      kind: PollKind.template,
      title: name ?? s.title,
      fields: {'spec': jsonEncode(s.toJson()), 'group': group},
    );
  }

  /// Applies an edited spec to an existing poll. Changing options on a poll
  /// that already has votes only happens after the caller confirmed it;
  /// with [newRound] every vote is cleared first.
  Future<void> edit(PollView p, PollSpec s, {required bool spanish, bool newRound = false}) async {
    if (newRound) await clearVotes(p);
    final before = [for (final o in p.choices) if (!o.isOtherOption) o.text.trim()].join('\n');
    final after = [for (final o in s.options) if (o.text.trim().isNotEmpty) o.text.trim()].join('\n');
    final optionsChanged = newRound || before != after;
    await _unwrap(_svc.updatePoll(p.poll.copyWith(
      question: s.title.trim(),
      description: s.description.trim().isEmpty ? null : s.description.trim(),
      expiresAt: s.closesAt,
      isAnonymous: p.poll.isAnonymous, // anonymity can't change after creation
    )));
    final extras = <String, OptionExtra>{};
    if (s.spec.engine == PollEngine.choice || s.spec.engine == PollEngine.perOption || s.spec.engine == PollEngine.tournament) {
      final keep = <String>{};
      for (final (i, o) in s.options.indexed) {
        if (o.text.trim().isEmpty) continue;
        if (o.id != null && p.options.any((x) => x.id == o.id)) {
          keep.add(o.id!);
          final old = p.options.firstWhere((x) => x.id == o.id);
          await _unwrap(_svc.updateOption(old.copyWith(text: o.text.trim(), sortOrder: i, colorHex: o.color), p.id));
          if (!o.extra.isEmpty) extras[o.id!] = o.extra;
        } else {
          final id = _uuid.v4();
          await _unwrap(_svc.addOption(PollOption(id: id, text: o.text.trim(), sortOrder: i, colorHex: o.color), p.id));
          keep.add(id);
          if (!o.extra.isEmpty) extras[id] = o.extra;
        }
      }
      for (final o in p.choices) {
        if (o.isOtherOption || p.meta.option(o.id).abstain) {
          if (p.meta.option(o.id).abstain) extras[o.id] = p.meta.option(o.id);
          continue;
        }
        if (!keep.contains(o.id)) await _unwrap(_svc.deleteOption(o.id));
      }
    }
    final fields = _metaFields(s, extras)
      ..remove('hashVoters')
      ..remove('creator');
    final cleared = {
      for (final k in ['category', 'tags', 'cover', 'attachments', 'collections', 'opensAt', 'repeat', 'quorum', 'threshold', 'minSelect', 'maxSelect', 'closeAfter', 'audience', 'audienceIds', 'config', 'opts', 'related'])
        k: null,
    };
    final stamp = DateTime.now().toUtc().toIso8601String();
    await updateMeta(p.id, {...cleared, ...fields, 'edited': stamp, if (optionsChanged) 'optionsEdited': stamp else 'optionsEdited': p.meta.str('optionsEdited')});
  }

  Future<String> duplicate(PollView p, {required bool spanish}) {
    final s = PollSpec.fromPoll(p)
      ..title = spanish ? '${p.title} (copia)' : '${p.title} (copy)'
      ..opensAt = null
      ..closesAt = p.closesAt != null && p.closesAt!.isBefore(DateTime.now()) ? null : p.closesAt;
    for (final o in s.options) {
      o.id = null;
    }
    s.creator = ref.read(pollIdentityProvider);
    return publish(s, spanish: spanish);
  }

  /// Starts a follow-up poll linked to [p].
  PollSpec followUpSpec(PollView p, {required bool spanish}) => PollSpec(
    title: spanish ? 'Seguimiento: ${p.title}' : 'Follow-up: ${p.title}',
    format: PollFormats.single,
    category: p.meta.category,
    related: [p.id],
    followUpOf: p.id,
    creator: ref.read(pollIdentityProvider),
  );

  // ── Voting ──

  Future<void> _cast(String pollId, String optionId, String key, String? response) =>
      _unwrap(_svc.castVote(CastPollVoteCommand(pollId: pollId, optionId: optionId, memberId: key, responseText: response)));

  Future<void> _remove(String voteId) => _unwrap(_svc.removeVote(voteId));

  String _keyFor(PollView p, String member, bool anonymously) =>
      anonymously && p.meta.optionalAnonymity ? hashedVoterKey(p.id, member) : voterKey(p, member);

  Future<void> _removeMine(PollView p, String member, {bool Function(PollVoteRef)? where}) async {
    for (final v in memberVotes(p, member)) {
      if (where == null || where(v)) await _remove(v.voteId);
    }
  }

  /// Choice formats: replaces the member's selection with [selected].
  Future<void> voteChoice(
    PollView p,
    String member,
    Set<String> selected, {
    String? otherText,
    String? reason,
    bool anonymously = false,
  }) async {
    final key = _keyFor(p, member, anonymously);
    final abstain = p.abstainOption?.id;
    var pick = selected;
    if (abstain != null && pick.contains(abstain)) pick = {abstain};
    final mine = memberVotes(p, member);
    for (final v in mine) {
      final keepOther = v.option.isOtherOption && pick.contains(v.option.id) && v.response == otherText;
      if (!pick.contains(v.option.id) || v.option.isOtherOption && !keepOther || reason != null) {
        await _remove(v.voteId);
      }
    }
    final had = {
      for (final v in mine)
        if (reason == null && (!v.option.isOtherOption || v.response == otherText)) v.option.id,
    };
    for (final id in pick) {
      if (had.contains(id)) continue;
      final opt = p.options.firstWhere((o) => o.id == id);
      final body = opt.isOtherOption ? (otherText ?? '') : null;
      await _cast(p.id, id, key, reason == null || reason.isEmpty ? body : withReason(body, reason));
    }
    await _afterVote(p.id);
  }

  /// Per-option formats: one value per option (rank, rating, points…).
  Future<void> votePerOption(PollView p, String member, Map<String, String> values, {String? reason, bool anonymously = false}) async {
    final key = _keyFor(p, member, anonymously);
    final prefix = p.spec.prefix!;
    await _removeMine(p, member);
    var first = true;
    for (final e in values.entries) {
      if (e.value.isEmpty) continue;
      await _cast(p.id, e.key, key, first && reason != null ? withReason('$prefix:${e.value}', reason) : '$prefix:${e.value}');
      first = false;
    }
    await _afterVote(p.id);
  }

  /// Single-answer formats (written answers, slider, questionnaire).
  Future<void> voteSingle(PollView p, String member, String value, {String? reason, bool anonymously = false}) async {
    final ans = p.answerOption;
    if (ans == null) return;
    await _removeMine(p, member);
    final body = '${p.spec.prefix}:$value';
    await _cast(p.id, ans.id, _keyFor(p, member, anonymously), withReason(body, reason));
    await _afterVote(p.id);
  }

  /// Tournament: picks [winner] in one matchup of the current round.
  Future<void> voteMatch(PollView p, String member, (String, String?) match, String winner) async {
    final round = 'round:${p.meta.round}';
    await _removeMine(p, member, where: (v) => (v.option.id == match.$1 || v.option.id == match.$2) && v.response == round);
    await _cast(p.id, winner, voterKey(p, member), round);
  }

  Future<void> withdraw(PollView p, String member) async {
    await _removeMine(p, member);
  }

  /// Adds an option suggested by a participant.
  Future<void> suggest(PollView p, String member, String text) async {
    final id = _uuid.v4();
    final order = p.options.fold<int>(0, (m, o) => math.max(m, o.sortOrder)) + 1;
    await _unwrap(_svc.addOption(PollOption(id: id, text: text.trim(), sortOrder: order), p.id));
    final opts = p.meta.map('opts')..[id] = OptionExtra(suggestedBy: p.isAnonymous ? null : member).toJson();
    await updateMeta(p.id, {'opts': opts});
  }

  Future<void> _afterVote(String pollId) async {
    // Let the stream deliver the new vote before checking closing rules.
    await Future<void>.delayed(const Duration(milliseconds: 150));
    final p = _view(pollId);
    if (p == null || !p.isOpen(DateTime.now())) return;
    final n = p.voters.length;
    final after = p.meta.closeAfter;
    var close = after != null && n >= after;
    if (!close && p.meta.closeWhenAll) {
      final eligible = eligibleMembers(p, ref.read(audienceContextProvider)) ?? ref.read(audienceContextProvider).memberIds;
      close = eligible.isNotEmpty && eligible.every((m) => memberHasVoted(p, m));
    }
    if (close) await closePoll(p);
  }

  /// Removes every vote (a new voting round), keeping the poll.
  Future<void> clearVotes(PollView p) async {
    for (final v in p.allVotes) {
      await _remove(v.id);
    }
    await updateMeta(p.id, {'round': p.meta.round + 1, 'bracket': null});
  }

  /// Tournament: records this round's results and starts the next.
  Future<void> advanceTournament(PollView p) async {
    final matches = tournamentMatches(p);
    final round = 'round:${p.meta.round}';
    final rows = <Map<String, Object?>>[];
    for (final (a, b) in matches) {
      int count(String? id) => id == null ? -1 : p.options.firstWhere((o) => o.id == id).votes.where((v) => v.responseText == round).length;
      final va = count(a);
      final vb = count(b);
      final aOrder = p.options.firstWhere((o) => o.id == a).sortOrder;
      final bOrder = b == null ? 1 << 30 : p.options.firstWhere((o) => o.id == b).sortOrder;
      final w = b == null || va > vb || (va == vb && aOrder <= bOrder) ? a : b;
      rows.add({'a': a, 'b': b, 'va': va < 0 ? 0 : va, 'vb': vb < 0 ? 0 : vb, 'w': w});
    }
    final history = [...(p.meta.f['bracket'] as List? ?? const []), rows];
    await updateMeta(p.id, {'bracket': history, 'round': p.meta.round + 1});
    if (rows.length == 1) await closePoll(p);
  }

  // ── Lifecycle ──

  Future<void> closePoll(PollView p) async {
    await _unwrap(_svc.closePoll(p.id));
    await updateMeta(p.id, {'closedAt': DateTime.now().toUtc().toIso8601String()});
  }

  /// Reopens a closed or expired poll. An expired closing time is cleared
  /// unless [until] gives a new one.
  Future<void> reopen(PollView p, {DateTime? until}) async {
    final expired = p.closesAt != null && !p.closesAt!.isAfter(DateTime.now());
    await _unwrap(_svc.updatePoll(p.poll.copyWith(isClosed: false, expiresAt: until ?? (expired ? null : p.closesAt))));
    await updateMeta(p.id, {'closedAt': null, 'reopenedAt': DateTime.now().toUtc().toIso8601String()});
  }

  Future<void> openNow(PollView p) => updateMeta(p.id, {'opensAt': null});

  Future<void> setArchived(PollView p, bool v) => updateMeta(p.id, {'archived': v ? true : null});
  Future<void> setPinned(PollView p, bool v) => updateMeta(p.id, {'pinned': v ? true : null});

  /// Saves for [member], or for the device when no one is picked.
  Future<void> toggleSaved(PollView p, String? member) {
    final who = member ?? '_';
    final set = p.meta.savedBy;
    set.contains(who) ? set.remove(who) : set.add(who);
    return updateMeta(p.id, {'savedBy': set.isEmpty ? null : set.toList()});
  }

  Future<void> react(PollView p, String emoji, String member) {
    final key = p.isAnonymous ? voterKey(p, member) : member;
    final r = p.meta.reactions;
    final l = r[emoji] ?? [];
    l.contains(key) ? l.remove(key) : l.add(key);
    if (l.isEmpty) {
      r.remove(emoji);
    } else {
      r[emoji] = l;
    }
    return updateMeta(p.id, {'reactions': r.isEmpty ? null : r});
  }

  Future<void> setCollections(PollView p, List<String> ids) =>
      updateMeta(p.id, {'collections': ids.isEmpty ? null : ids});

  /// Moves a poll to the trash; nothing is lost until it's emptied.
  Future<void> deletePoll(PollView p) =>
      updateMeta(p.id, {'trashedAt': DateTime.now().toUtc().toIso8601String()});

  Future<void> restorePoll(PollView p) => updateMeta(p.id, {'trashedAt': null});

  /// Permanently deletes a trashed poll with its votes and discussion.
  Future<void> purgePoll(PollView p) async {
    await _unwrap(_svc.deletePoll(p.id));
    final recs = ref.read(pollRecordsProvider);
    for (final r in [...recs[PollKind.meta]!, ...recs[PollKind.comment]!]) {
      if (r.parentId == p.id) await _t.delete(r.id);
    }
  }

  /// Empties trash entries older than [days].
  Future<void> purgeOldTrash({int days = 30}) async {
    final cutoff = DateTime.now().subtract(Duration(days: days));
    for (final p in ref.read(pollTrashProvider)) {
      final t = DateTime.tryParse(p.meta.str('trashedAt') ?? '');
      if (t != null && t.isBefore(cutoff)) await purgePoll(p);
    }
  }

  // ── Decisions ──

  Future<void> setDecision(PollView p, Map<String, Object?> changes) => updateMeta(p.id, changes);

  // ── Comments ──

  Future<void> addComment(
    PollView p, {
    required String text,
    String? author,
    String? replyTo,
    String? quote,
    String? optionRef,
    String? image,
    String? gif,
    String? sticker,
    String? stickerMedia,
    bool anonymous = false,
  }) async {
    final anon = anonymous || p.meta.anonComments;
    final mentions = RegExp(r'@\[([^\]]+)\]').allMatches(text).map((m) => m.group(1)!).toList();
    await _t.create(
      kind: PollKind.comment,
      parentId: p.id,
      title: text,
      memberId: anon ? null : author,
      fields: {
        'replyTo': replyTo,
        'quote': quote,
        'option': optionRef,
        'image': image,
        'gif': gif,
        'sticker': sticker,
        'stickerMedia': stickerMedia,
        'anon': anon ? true : null,
        'mentions': mentions.isEmpty ? null : mentions,
      },
    );
  }

  Future<void> editComment(TrackerRecord c, String text) =>
      _t.save(c.copyWith(title: text).withFields({'edited': DateTime.now().toUtc().toIso8601String()}));

  Future<void> deleteComment(TrackerRecord c) async {
    // Keep replies readable: a parent with replies becomes a placeholder.
    final hasReplies = ref.read(pollCommentsProvider).any((x) => x.str('replyTo') == c.id);
    if (hasReplies) {
      await _t.save(c.copyWith(title: '').withFields({'deleted': true, 'image': null, 'gif': null, 'sticker': null}));
    } else {
      await _t.delete(c.id);
    }
  }

  Future<void> pinComment(TrackerRecord c, bool v) => _t.save(c.withFields({'pinned': v ? true : null}));

  Future<void> reactComment(TrackerRecord c, String emoji, String member) {
    final r = {
      for (final e in (c.fields['reactions'] as Map? ?? const {}).entries)
        '${e.key}': [for (final x in (e.value as List? ?? const [])) '$x'],
    };
    final l = r[emoji] ?? [];
    l.contains(member) ? l.remove(member) : l.add(member);
    l.isEmpty ? r.remove(emoji) : r[emoji] = l;
    return _t.save(c.withFields({'reactions': r.isEmpty ? null : r}));
  }

  // ── Settings, categories, collections ──

  Future<void> saveSettings(Map<String, Object?> changes) async {
    final rec = ref.read(pollSettingsProvider).record;
    if (rec == null) {
      await _t.create(kind: PollKind.settings, fields: {
        for (final e in changes.entries)
          if (e.value != null) e.key: e.value,
      });
    } else {
      await _t.save(rec.withFields(changes));
    }
  }

  Future<TrackerRecord> createCategory(String name, {int? color, String? emoji, String? description}) =>
      _t.create(kind: PollKind.category, title: name, fields: {'color': color, 'emoji': emoji, 'desc': description});

  Future<TrackerRecord> createCollection(String name, {String? parent}) {
    final n = ref.read(pollCollectionsProvider).length;
    return _t.create(kind: PollKind.collection, title: name, sortOrder: n, fields: {'parent': parent});
  }

  Future<void> saveRecord(TrackerRecord r) => _t.save(r);
  Future<void> deleteRecord(String id) => _t.delete(id);

  // ── Recurring polls ──

  /// Creates the next copy of each repeating poll whose period has passed.
  Future<void> spawnRecurring() async {
    final now = DateTime.now();
    for (final p in ref.read(pollViewsProvider)) {
      final rep = p.meta.repeat;
      if (rep == null || p.meta.flag('spawned') || p.meta.archived) continue;
      final start = p.opensAt ?? p.poll.createdAt;
      final next = nextOccurrence(rep, start);
      if (next == null || next.isAfter(now)) continue;
      final s = PollSpec.fromPoll(p);
      for (final o in s.options) {
        o.id = null;
      }
      final length = p.closesAt?.difference(start);
      s
        ..opensAt = next
        ..closesAt = length == null ? null : next.add(length)
        ..related = [p.id]
        ..creator = p.meta.creator;
      await updateMeta(p.id, {'spawned': true});
      final id = await publish(s, spanish: false);
      await updateMeta(id, {'previous': p.id});
      if (p.isOpen(now)) await closePoll(p);
    }
  }
}

final pollActionsProvider = Provider<PollActions>(PollActions.new);

/// The voter's identity in a poll context, and whether they may vote.
({String? member, bool eligible}) pollVoter(WidgetRef ref, PollView p) {
  final me = ref.watch(pollIdentityProvider);
  final ctx = ref.watch(audienceContextProvider);
  return (member: me, eligible: canVote(p, ctx, me));
}

/// Display text for an option (dates and times are stored in ISO form).
String optionLabel(BuildContext context, PollView p, PollOption o) {
  if (o.isOtherOption) return tr(context, 'Other', 'Otra');
  switch (p.format) {
    case PollFormats.date:
      final d = DateTime.tryParse(o.text);
      if (d != null) return fmtDate(context, d);
    case PollFormats.availability:
      final d = DateTime.tryParse(o.text);
      if (d != null) return '${fmtDate(context, d)} · ${fmtTime(context, d)}';
    case PollFormats.time:
      final parts = o.text.split(':');
      if (parts.length == 2) {
        final h = int.tryParse(parts[0]);
        final m = int.tryParse(parts[1]);
        if (h != null && m != null) return fmtTime(context, DateTime(2000, 1, 1, h, m));
      }
  }
  return o.text;
}

String fmtTime(BuildContext c, DateTime t) => DateFormat.jm(c.dateLocale).format(t);
String fmtDate(BuildContext c, DateTime t) => DateFormat.yMMMd(c.dateLocale).format(t);
String fmtDayTime(BuildContext c, DateTime t) => DateFormat.MMMEd(c.dateLocale).add_jm().format(t);
String fmtShortDay(BuildContext c, DateTime t) => DateFormat.MMMd(c.dateLocale).format(t);
