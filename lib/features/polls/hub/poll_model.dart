import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import 'package:prism_plurality/domain/models/poll.dart';
import 'package:prism_plurality/domain/models/poll_option.dart';
import 'package:prism_plurality/domain/models/poll_vote.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/polls/advanced/poll_advanced.dart'
    show pollMetaKind, PollType;

// ─────────────────────────────── Record kinds ───────────────────────────────

/// Tracker record kinds used by Polls. Core poll data (question, options,
/// votes) stays in the synced poll tables; these hold everything else.
abstract final class PollKind {
  /// Per-poll metadata (parentId = poll id). Existed before the redesign.
  static const meta = pollMetaKind;
  static const comment = 'poll.comment';
  static const category = 'poll.category';
  static const collection = 'poll.collection';
  static const template = 'poll.template';
  static const draft = 'poll.draft';
  static const settings = 'poll.settings';
  static const all = [meta, comment, category, collection, template, draft, settings];
}

// ─────────────────────────────── Formats ────────────────────────────────────

/// How votes for a format are stored.
enum PollEngine {
  /// Pick option(s); one vote row per selected option.
  choice,

  /// A value for every option (`prefix:value` in the vote's response).
  perOption,

  /// One hidden option holds each voter's single answer.
  single,

  /// Head-to-head rounds; one choice per matchup.
  tournament,
}

@immutable
class PollFormat {
  const PollFormat(
    this.id,
    this.en,
    this.es,
    this.helpEn,
    this.helpEs,
    this.engine, {
    this.prefix,
    this.multi = false,
  });

  final String id;
  final String en;
  final String es;
  final String helpEn;
  final String helpEs;
  final PollEngine engine;

  /// Response prefix for [PollEngine.perOption] and [PollEngine.single].
  final String? prefix;

  /// Whether several options can be picked by default.
  final bool multi;
}

abstract final class PollFormats {
  static const quick = 'quick';
  static const single = 'single';
  static const multiple = 'multiple';
  static const ranking = 'ranking';
  static const scale = 'scale';
  static const stars = 'stars';
  static const emoji = 'emoji';
  static const open = 'open';
  static const image = 'image';
  static const date = 'date';
  static const time = 'time';
  static const availability = 'availability';
  static const agreement = 'agreement';
  static const slider = 'slider';
  static const priority = 'priority';
  static const budget = 'budget';
  static const tournament = 'tournament';
  static const thisOrThat = 'this_or_that';
  static const matrix = 'matrix';
  static const questionnaire = 'questionnaire';
  static const suggestion = 'suggestion';
  static const consensus = 'consensus';
  static const preference = 'preference';
  static const feedback = 'feedback';

  static const list = <PollFormat>[
    PollFormat(quick, 'Quick poll', 'Encuesta rápida', 'Yes, no, maybe or abstain.', 'Sí, no, quizás o abstención.', PollEngine.choice),
    PollFormat(single, 'Single choice', 'Opción única', 'Pick one option.', 'Elige una opción.', PollEngine.choice),
    PollFormat(multiple, 'Multiple choice', 'Opción múltiple', 'Pick as many as allowed.', 'Elige las que se permitan.', PollEngine.choice, multi: true),
    PollFormat(ranking, 'Ranking', 'Clasificación', 'Put options in order of preference.', 'Ordena las opciones por preferencia.', PollEngine.perOption, prefix: 'rank'),
    PollFormat(scale, 'Rating scale', 'Escala numérica', 'Choose a number on a scale.', 'Elige un número en una escala.', PollEngine.choice),
    PollFormat(stars, 'Star rating', 'Estrellas', 'Rate each option with stars.', 'Puntúa cada opción con estrellas.', PollEngine.perOption, prefix: 'rating'),
    PollFormat(emoji, 'Emoji rating', 'Valoración con emoji', 'Answer with an emoji.', 'Responde con un emoji.', PollEngine.choice),
    PollFormat(open, 'Open-ended', 'Respuesta abierta', 'Write an answer.', 'Escribe una respuesta.', PollEngine.single, prefix: 'text'),
    PollFormat(image, 'Image poll', 'Encuesta con imágenes', 'Vote between pictures.', 'Vota entre imágenes.', PollEngine.choice),
    PollFormat(date, 'Date poll', 'Encuesta de fechas', 'Pick the dates that work.', 'Elige las fechas que te van bien.', PollEngine.choice, multi: true),
    PollFormat(time, 'Time poll', 'Encuesta de horas', 'Pick the times that work.', 'Elige las horas que te van bien.', PollEngine.choice, multi: true),
    PollFormat(availability, 'Availability', 'Disponibilidad', 'Mark yes, maybe or no for each slot.', 'Marca sí, quizás o no en cada franja.', PollEngine.perOption, prefix: 'avail'),
    PollFormat(agreement, 'Agreement scale', 'Escala de acuerdo', 'Strongly agree to strongly disagree.', 'De muy de acuerdo a muy en desacuerdo.', PollEngine.choice),
    PollFormat(slider, 'Slider', 'Deslizador', 'Pick a value in a range.', 'Elige un valor en un rango.', PollEngine.single, prefix: 'value'),
    PollFormat(priority, 'Priority', 'Prioridades', 'Decide what comes first.', 'Decide qué va primero.', PollEngine.perOption, prefix: 'rank'),
    PollFormat(budget, 'Budget allocation', 'Reparto de puntos', 'Share a fixed number of points.', 'Reparte un número fijo de puntos.', PollEngine.perOption, prefix: 'points'),
    PollFormat(tournament, 'Tournament', 'Torneo', 'Head-to-head elimination rounds.', 'Rondas eliminatorias cara a cara.', PollEngine.tournament),
    PollFormat(thisOrThat, 'This or that', 'Esto o aquello', 'Compare two choices.', 'Compara dos opciones.', PollEngine.choice),
    PollFormat(matrix, 'Matrix', 'Matriz', 'Answer several statements on one scale.', 'Responde varias afirmaciones con una escala.', PollEngine.perOption, prefix: 'col'),
    PollFormat(questionnaire, 'Questionnaire', 'Cuestionario', 'Several questions in one survey.', 'Varias preguntas en una encuesta.', PollEngine.single, prefix: 'ans'),
    PollFormat(suggestion, 'Suggestions', 'Sugerencias', 'Everyone can add options to vote on.', 'Cualquiera puede añadir opciones.', PollEngine.choice, multi: true),
    PollFormat(consensus, 'Consensus', 'Consenso', 'Support, stand aside or block.', 'Apoyar, abstenerse o bloquear.', PollEngine.choice),
    PollFormat(preference, 'Preferences', 'Preferencias', 'A choice for each category.', 'Una elección por categoría.', PollEngine.perOption, prefix: 'pick'),
    PollFormat(feedback, 'Anonymous feedback', 'Opinión anónima', 'Written feedback with no names.', 'Opiniones escritas sin nombres.', PollEngine.single, prefix: 'text'),
  ];

  static final _byId = {for (final f in list) f.id: f};

  static PollFormat of(String id) => _byId[id] ?? list[1];

  static const defaultShortcuts = [quick, multiple, stars, ranking, open];
}

/// Icon for a poll format.
IconData pollFormatIcon(String id) => switch (id) {
  PollFormats.quick => PhosphorIcons.checkSquare(),
  PollFormats.single => PhosphorIcons.radioButton(),
  PollFormats.multiple => PhosphorIcons.listChecks(),
  PollFormats.ranking => PhosphorIcons.arrowsDownUp(),
  PollFormats.scale => PhosphorIcons.numberSquareFive(),
  PollFormats.stars => PhosphorIcons.star(),
  PollFormats.emoji => PhosphorIcons.smiley(),
  PollFormats.open => PhosphorIcons.chatText(),
  PollFormats.image => PhosphorIcons.image(),
  PollFormats.date => PhosphorIcons.calendarBlank(),
  PollFormats.time => PhosphorIcons.clock(),
  PollFormats.availability => PhosphorIcons.calendarCheck(),
  PollFormats.agreement => PhosphorIcons.thumbsUp(),
  PollFormats.slider => PhosphorIcons.sliders(),
  PollFormats.priority => PhosphorIcons.flag(),
  PollFormats.budget => PhosphorIcons.coins(),
  PollFormats.tournament => PhosphorIcons.trophy(),
  PollFormats.thisOrThat => PhosphorIcons.arrowsLeftRight(),
  PollFormats.matrix => PhosphorIcons.gridFour(),
  PollFormats.questionnaire => PhosphorIcons.clipboardText(),
  PollFormats.suggestion => PhosphorIcons.lightbulb(),
  PollFormats.consensus => PhosphorIcons.handshake(),
  PollFormats.preference => PhosphorIcons.slidersHorizontal(),
  PollFormats.feedback => PhosphorIcons.envelopeSimple(),
  _ => PhosphorIcons.chartBar(),
};

/// Maps the five pre-redesign type ids onto formats.
String normalizeFormat(String? stored, {bool multi = false}) => switch (stored) {
  null || '' || PollType.choice => multi ? PollFormats.multiple : PollFormats.single,
  PollType.yesNo => PollFormats.quick,
  PollType.scale => PollFormats.scale,
  PollType.ranked => PollFormats.ranking,
  PollType.rating => PollFormats.stars,
  _ => PollFormats._byId.containsKey(stored) ? stored : PollFormats.single,
};

// ─────────────────────────────── Option presets ─────────────────────────────

const agreementLevels = [
  ('Strongly agree', 'Muy de acuerdo'),
  ('Agree', 'De acuerdo'),
  ('Neutral', 'Neutral'),
  ('Disagree', 'En desacuerdo'),
  ('Strongly disagree', 'Muy en desacuerdo'),
];

const consensusLevels = [
  ('Support', 'Apoyo'),
  ('Stand aside', 'Me aparto'),
  ('Block', 'Bloqueo'),
];

const quickLevels = [
  ('yes', 'Yes', 'Sí'),
  ('no', 'No', 'No'),
  ('maybe', 'Maybe', 'Quizás'),
  ('abstain', 'Abstain', 'Abstención'),
];

const defaultEmojiScale = ['😍', '🙂', '😐', '🙁', '😣'];

// ─────────────────────────────── Option extras ──────────────────────────────

/// Extra presentation for an option (stored in the meta record's `opts`).
@immutable
class OptionExtra {
  const OptionExtra({
    this.emoji,
    this.image,
    this.description,
    this.member,
    this.attachment,
    this.choices = const [],
    this.abstain = false,
    this.suggestedBy,
  });

  final String? emoji;

  /// Media id of a picture.
  final String? image;
  final String? description;

  /// A headmate this option stands for (shows their picture).
  final String? member;

  /// A link or note attached to the option.
  final String? attachment;

  /// Preference polls: the choices for this category.
  final List<String> choices;
  final bool abstain;

  /// Who suggested the option (suggestion polls).
  final String? suggestedBy;

  factory OptionExtra.fromJson(Object? j) {
    if (j is! Map) return const OptionExtra();
    return OptionExtra(
      emoji: j['emoji'] as String?,
      image: j['image'] as String?,
      description: j['desc'] as String?,
      member: j['member'] as String?,
      attachment: j['attach'] as String?,
      choices: [for (final c in (j['choices'] as List? ?? const [])) '$c'],
      abstain: j['abstain'] == true,
      suggestedBy: j['by'] as String?,
    );
  }

  Map<String, Object?> toJson() => {
    if (emoji != null && emoji!.isNotEmpty) 'emoji': emoji,
    if (image != null) 'image': image,
    if (description != null && description!.isNotEmpty) 'desc': description,
    if (member != null) 'member': member,
    if (attachment != null && attachment!.isNotEmpty) 'attach': attachment,
    if (choices.isNotEmpty) 'choices': choices,
    if (abstain) 'abstain': true,
    if (suggestedBy != null) 'by': suggestedBy,
  };

  bool get isEmpty => toJson().isEmpty;
}

// ─────────────────────────────── Meta ───────────────────────────────────────

abstract final class ResultsVisibility {
  static const always = 'always';
  static const afterVote = 'voted';
  static const afterClose = 'closed';
}

abstract final class TieRule {
  static const none = 'none';
  static const firstListed = 'first';
  static const revote = 'revote';
  static const creator = 'creator';
}

abstract final class DecisionStatus {
  static const reached = 'reached';
  static const awaiting = 'awaiting';
  static const accepted = 'accepted';
  static const rejected = 'rejected';
  static const discuss = 'discuss';
  static const revote = 'revote';
  static const postponed = 'postponed';
  static const implemented = 'implemented';
  static const archived = 'archived';
  static const all = [reached, awaiting, accepted, rejected, discuss, revote, postponed, implemented, archived];

  static (String, String) label(String s) => switch (s) {
    reached => ('Decision reached', 'Decisión tomada'),
    awaiting => ('Awaiting confirmation', 'Pendiente de confirmar'),
    accepted => ('Accepted', 'Aceptada'),
    rejected => ('Rejected', 'Rechazada'),
    discuss => ('Needs more discussion', 'Necesita más debate'),
    revote => ('Needs another vote', 'Necesita otra votación'),
    postponed => ('Postponed', 'Aplazada'),
    implemented => ('Implemented', 'Llevada a cabo'),
    archived => ('Archived', 'Archivada'),
    _ => (s, s),
  };
}

/// Who a poll is for.
abstract final class AudienceMode {
  static const all = 'all';
  static const members = 'members';
  static const groups = 'groups';
  static const subsystems = 'subsystems';
  static const roles = 'roles';
}

/// Read access to a poll's metadata record. Decodes the JSON once.
class PollMeta {
  PollMeta(this.record) : f = record?.fields ?? const {};
  final TrackerRecord? record;
  final Map<String, dynamic> f;

  String? str(String k) {
    final v = f[k];
    return v is String && v.isNotEmpty ? v : null;
  }

  int? integer(String k) {
    final v = f[k];
    return v is num ? v.toInt() : int.tryParse('${v ?? ''}');
  }

  double? number(String k) {
    final v = f[k];
    return v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
  }

  bool flag(String k) => f[k] == true;

  List<String> strings(String k) => [
    for (final x in (f[k] as List? ?? const []))
      if (x != null) '$x',
  ];

  DateTime? date(String k) => DateTime.tryParse(str(k) ?? '')?.toLocal();

  Map<String, dynamic> map(String k) {
    final v = f[k];
    return v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
  }

  String? get category => str('category');
  List<String> get tags => strings('tags');
  String? get cover => str('cover');
  String? get creator => str('creator');
  List<String> get attachments => strings('attachments');
  List<String> get collections => strings('collections');
  bool get pinned => flag('pinned');
  bool get archived => flag('archived');
  Set<String> get savedBy => strings('savedBy').toSet();
  DateTime? get opensAt => date('opensAt');
  String get results => str('results') ?? ResultsVisibility.always;
  bool get allowChange => f['allowChange'] != false;
  bool get allowWithdraw => f['allowWithdraw'] != false;
  String get reason => str('reason') ?? 'off';
  int? get quorum => integer('quorum');
  double? get threshold => number('threshold');
  String get tie => str('tie') ?? TieRule.none;
  int? get minSelect => integer('minSelect');
  int? get maxSelect => integer('maxSelect');
  bool get randomize => flag('randomize');
  bool get allowSuggestions => flag('allowSuggest');
  int? get closeAfter => integer('closeAfter');
  bool get closeWhenAll => flag('closeWhenAll');
  String? get repeat => str('repeat');
  bool get hashVoters => flag('hashVoters');
  bool get optionalAnonymity => flag('optionalAnon');
  bool get discussion => f['discussion'] != false;
  bool get lockOnClose => flag('lockOnClose');
  bool get anonComments => flag('anonComments');
  String get commentAccess => str('commentAccess') ?? 'everyone';
  String get audienceMode => str('audience') ?? AudienceMode.all;
  List<String> get audienceIds => strings('audienceIds');
  Map<String, dynamic> get config => map('config');
  Map<String, List<String>> get reactions => {
    for (final e in map('reactions').entries)
      e.key: [for (final x in (e.value as List? ?? const [])) '$x'],
  };
  String? get decision => str('decision');
  List<String> get related => strings('related');
  String? get followUpOf => str('followUpOf');
  int get round => integer('round') ?? 1;

  OptionExtra option(String id) => OptionExtra.fromJson(map('opts')[id]);
}

// ─────────────────────────────── Poll view ──────────────────────────────────

enum PollStatus { scheduled, active, closed, expired }

/// A poll with its options, votes and metadata, ready for display.
class PollView {
  PollView(this.poll, TrackerRecord? metaRecord, {this.commentCount = 0, this.lastCommentAt})
    : meta = PollMeta(metaRecord);

  final Poll poll;
  final PollMeta meta;
  final int commentCount;
  final DateTime? lastCommentAt;

  String get id => poll.id;
  String get title => poll.question;
  String? get description => poll.description;

  late final String format = normalizeFormat(meta.str('type'), multi: poll.allowsMultipleVotes);
  PollFormat get spec => PollFormats.of(format);

  List<PollOption> get options => poll.options;

  /// Options people choose between (hides the single-answer holder).
  late final List<PollOption> choices = [
    for (final o in poll.options)
      if (spec.engine != PollEngine.single || o.isOtherOption) o,
  ];

  /// The hidden option that stores single answers.
  PollOption? get answerOption => spec.engine == PollEngine.single
      ? poll.options.where((o) => !o.isOtherOption).firstOrNull
      : null;

  PollOption? get abstainOption =>
      poll.options.where((o) => meta.option(o.id).abstain).firstOrNull;

  bool get isAnonymous => poll.isAnonymous;
  bool get multi => poll.allowsMultipleVotes;
  DateTime? get closesAt => poll.expiresAt;
  DateTime? get opensAt => meta.opensAt;

  PollStatus status(DateTime now) {
    if (poll.isClosed) return PollStatus.closed;
    if (poll.expiresAt != null && !poll.expiresAt!.isAfter(now)) return PollStatus.expired;
    if (opensAt != null && opensAt!.isAfter(now)) return PollStatus.scheduled;
    return PollStatus.active;
  }

  bool isOpen(DateTime now) => status(now) == PollStatus.active;
  bool isFinished(DateTime now) {
    final s = status(now);
    return s == PollStatus.closed || s == PollStatus.expired;
  }

  late final List<PollVote> allVotes = [for (final o in poll.options) ...o.votes];

  /// Distinct voter keys (member ids, or hashed keys for anonymous polls).
  late final Set<String> voters = {for (final v in allVotes) v.memberId};

  List<PollVote> votesBy(String key) => [
    for (final v in allVotes)
      if (v.memberId == key) v,
  ];

  bool hasVoted(String key) => voters.contains(key);

  DateTime get updatedAt {
    var t = meta.record?.modifiedAt ?? poll.createdAt;
    for (final v in allVotes) {
      if (v.votedAt.isAfter(t)) t = v.votedAt;
    }
    if (lastCommentAt != null && lastCommentAt!.isAfter(t)) t = lastCommentAt!;
    return t;
  }

  int get reactionCount => meta.reactions.values.fold(0, (s, l) => s + l.length);

  /// When the poll stopped taking votes (closing time or last change).
  DateTime? finishedAt(DateTime now) {
    if (!isFinished(now)) return null;
    if (poll.expiresAt != null && !poll.expiresAt!.isAfter(now)) return poll.expiresAt;
    return meta.date('closedAt') ?? meta.record?.modifiedAt ?? poll.createdAt;
  }
}

/// Stable key a member votes under. Anonymous polls created by the studio
/// store a one-way hash so votes can't be traced back through the database,
/// exports or sync; older anonymous polls kept plain ids.
String voterKey(PollView p, String memberId) =>
    p.meta.hashVoters ? hashedVoterKey(p.id, memberId) : memberId;

/// One-way key for anonymous votes.
String hashedVoterKey(String pollId, String memberId) =>
    'anon:${sha256.convert(utf8.encode('$pollId:$memberId')).toString().substring(0, 24)}';

bool isHashedVoter(String key) => key.startsWith('anon:');

// ─────────────────────────────── Eligibility ────────────────────────────────

/// What eligibility checks need to know about the system.
class AudienceContext {
  const AudienceContext({
    required this.memberIds,
    this.groupMembers = const {},
    this.subsystemMembers = const {},
    this.roleMembers = const {},
  });

  final Set<String> memberIds;
  final Map<String, Set<String>> groupMembers;
  final Map<String, Set<String>> subsystemMembers;

  /// Front status id (and subsystem role names) → members.
  final Map<String, Set<String>> roleMembers;
}

/// Members who may vote, or null for everyone.
Set<String>? eligibleMembers(PollView p, AudienceContext c) {
  final ids = p.meta.audienceIds;
  switch (p.meta.audienceMode) {
    case AudienceMode.members:
      return ids.toSet();
    case AudienceMode.groups:
      return {for (final g in ids) ...?c.groupMembers[g]};
    case AudienceMode.subsystems:
      return {for (final s in ids) ...?c.subsystemMembers[s]};
    case AudienceMode.roles:
      return {for (final r in ids) ...?c.roleMembers[r]};
    default:
      return null;
  }
}

bool canVote(PollView p, AudienceContext c, String? memberId) {
  if (memberId == null) return false;
  final e = eligibleMembers(p, c);
  return e == null || e.contains(memberId);
}

// ─────────────────────────────── Results ────────────────────────────────────

/// Parses `prefix:value` vote responses.
String? responseValue(String? response, String prefix) {
  if (response == null || !response.startsWith('$prefix:')) return null;
  return response.substring(prefix.length + 1);
}

int? responseInt(String? r, String prefix) => int.tryParse(responseValue(r, prefix) ?? '');
double? responseNum(String? r, String prefix) => double.tryParse(responseValue(r, prefix) ?? '');

/// Text a voter attached to a vote ("why I picked this"), stored after `||`.
String? voteReason(String? response) {
  if (response == null) return null;
  final i = response.indexOf('||');
  if (i < 0) return null;
  final t = response.substring(i + 2).trim();
  return t.isEmpty ? null : t;
}

/// Response text without an attached reason.
String? voteBody(String? response) {
  if (response == null) return null;
  final i = response.indexOf('||');
  return i < 0 ? response : response.substring(0, i);
}

String withReason(String? body, String? reason) {
  final b = body ?? '';
  final r = reason?.trim() ?? '';
  return r.isEmpty ? b : '$b||$r';
}

@immutable
class OptionTally {
  const OptionTally(this.option, this.score, this.voters, {this.average, this.extra = const {}});
  final PollOption option;

  /// Votes (choice), Borda points (rank), average (stars), points (budget),
  /// availability score.
  final double score;
  final int voters;
  final double? average;

  /// Breakdown, e.g. availability yes/maybe/no or matrix column counts.
  final Map<String, int> extra;
}

@immutable
class PollOutcome {
  const PollOutcome({
    required this.tallies,
    required this.totalVoters,
    required this.totalSelections,
    required this.abstentions,
    this.winners = const [],
    this.runnerUp,
    this.quorumMet,
    this.thresholdMet,
    this.passed,
  });

  /// Best first.
  final List<OptionTally> tallies;
  final int totalVoters;
  final int totalSelections;
  final int abstentions;
  final List<OptionTally> winners;
  final OptionTally? runnerUp;
  final bool? quorumMet;
  final bool? thresholdMet;

  /// Consensus / threshold verdict when the poll defines one.
  final bool? passed;

  bool get tied => winners.length > 1;
  OptionTally? get leader => winners.length == 1 ? winners.first : null;

  /// Share of voters who picked [t] (0–1).
  double voterShare(OptionTally t) => totalVoters == 0 ? 0 : t.voters / totalVoters;

  /// Share of all selections (multiple choice), 0–1.
  double selectionShare(OptionTally t) => totalSelections == 0 ? 0 : t.voters / totalSelections;
}

/// Works out the results for any format. Nothing is invented: options with
/// no votes score zero and polls without votes have no winner.
PollOutcome computeOutcome(PollView p) {
  final spec = p.spec;
  final abstain = p.abstainOption;
  final counted = [
    for (final o in p.choices)
      if (o.id != abstain?.id) o,
  ];
  final tallies = <OptionTally>[];
  var higherIsBetter = true;

  switch (spec.engine) {
    case PollEngine.choice:
    case PollEngine.tournament:
      for (final o in counted) {
        final n = o.votes.map((v) => v.memberId).toSet().length;
        tallies.add(OptionTally(o, n.toDouble(), n));
      }
    case PollEngine.perOption:
      final prefix = spec.prefix!;
      for (final o in counted) {
        final raw = [for (final v in o.votes) responseValue(voteBody(v.responseText), prefix)].whereType<String>().toList();
        switch (prefix) {
          case 'rank':
            final n = counted.length;
            final ranks = raw.map(int.tryParse).whereType<int>().toList();
            tallies.add(OptionTally(
              o,
              ranks.fold(0.0, (s, r) => s + (n - r + 1).clamp(0, n)),
              ranks.length,
              average: ranks.isEmpty ? null : ranks.reduce((a, b) => a + b) / ranks.length,
            ));
          case 'rating':
            final r = raw.map(double.tryParse).whereType<double>().toList();
            final avg = r.isEmpty ? null : r.reduce((a, b) => a + b) / r.length;
            final dist = <String, int>{};
            for (final x in r) {
              dist['${x.round()}'] = (dist['${x.round()}'] ?? 0) + 1;
            }
            tallies.add(OptionTally(o, avg ?? 0, r.length, average: avg, extra: dist));
          case 'points':
            final pts = raw.map(double.tryParse).whereType<double>().toList();
            tallies.add(OptionTally(o, pts.fold(0.0, (s, x) => s + x), pts.where((x) => x > 0).length));
          case 'avail':
            final yes = raw.where((x) => x == 'yes').length;
            final maybe = raw.where((x) => x == 'maybe').length;
            final no = raw.where((x) => x == 'no').length;
            tallies.add(OptionTally(o, yes + maybe * 0.5, yes + maybe, extra: {'yes': yes, 'maybe': maybe, 'no': no}));
          default: // col, pick
            final dist = <String, int>{};
            for (final x in raw) {
              dist[x] = (dist[x] ?? 0) + 1;
            }
            final top = dist.values.fold(0, math.max);
            tallies.add(OptionTally(o, top.toDouble(), raw.length, extra: dist));
        }
      }
    case PollEngine.single:
      final ans = p.answerOption;
      if (ans != null) {
        tallies.add(OptionTally(ans, ans.votes.length.toDouble(), ans.votes.length));
      }
  }
  if (spec.engine == PollEngine.perOption && spec.prefix == 'rank') higherIsBetter = true;

  // Consensus passes with no blocks; abstain/other never "win".
  tallies.sort((a, b) => higherIsBetter ? b.score.compareTo(a.score) : a.score.compareTo(b.score));
  final scored = tallies.where((t) => t.score > 0 && !t.option.isOtherOption).toList();
  var winners = <OptionTally>[];
  if (spec.engine != PollEngine.single && scored.isNotEmpty && spec.prefix != 'col' && spec.prefix != 'pick') {
    final top = scored.first.score;
    winners = [for (final t in scored) if (t.score == top) t];
    if (winners.length > 1 && p.meta.tie == TieRule.firstListed) {
      winners.sort((a, b) => a.option.sortOrder.compareTo(b.option.sortOrder));
      winners = [winners.first];
    }
  }
  final runnerUp = scored.where((t) => !winners.contains(t)).firstOrNull;

  final voters = p.voters.length;
  final abstentions = abstain == null ? 0 : abstain.votes.map((v) => v.memberId).toSet().length;
  final selections = [for (final o in counted) ...o.votes].length;
  final quorum = p.meta.quorum;
  final quorumMet = quorum == null ? null : voters >= quorum;
  final threshold = p.meta.threshold;
  bool? thresholdMet;
  if (threshold != null && winners.length == 1 && spec.engine == PollEngine.choice) {
    final share = voters - abstentions <= 0 ? 0 : winners.first.voters / (voters - abstentions);
    thresholdMet = share * 100 >= threshold;
  }
  bool? passed;
  if (p.format == PollFormats.consensus) {
    final block = counted.where((o) => o.sortOrder == 2 || o.text == consensusLevels[2].$1).expand((o) => o.votes).length;
    final support = counted.where((o) => o.sortOrder == 0).expand((o) => o.votes).length;
    passed = voters > 0 && block == 0 && support > 0 && (quorumMet ?? true);
  } else if (thresholdMet != null) {
    passed = thresholdMet && (quorumMet ?? true);
  }

  return PollOutcome(
    tallies: tallies,
    totalVoters: voters,
    totalSelections: selections,
    abstentions: abstentions,
    winners: winners,
    runnerUp: runnerUp,
    quorumMet: quorumMet,
    thresholdMet: thresholdMet,
    passed: passed,
  );
}

@immutable
class NumberSummary {
  const NumberSummary(this.values);
  final List<double> values;
  int get count => values.length;
  double? get mean => values.isEmpty ? null : values.reduce((a, b) => a + b) / values.length;
  double? get median {
    if (values.isEmpty) return null;
    final s = [...values]..sort();
    final m = s.length ~/ 2;
    return s.length.isOdd ? s[m] : (s[m - 1] + s[m]) / 2;
  }

  double? get min => values.isEmpty ? null : values.reduce(math.min);
  double? get max => values.isEmpty ? null : values.reduce(math.max);
}

/// Values from a slider poll, or numbers from a numeric scale.
NumberSummary numberSummary(PollView p) {
  if (p.format == PollFormats.slider) {
    return NumberSummary([
      for (final v in p.answerOption?.votes ?? const <PollVote>[])
        ?responseNum(voteBody(v.responseText), 'value'),
    ]);
  }
  return NumberSummary([
    for (final o in p.choices)
      if (double.tryParse(o.text.trim()) case final n?)
        for (final _ in o.votes) n,
  ]);
}

/// Written answers (open-ended and feedback polls), newest first.
List<PollVote> writtenAnswers(PollView p) {
  final out = [
    ...?p.answerOption?.votes.where((v) => (responseValue(voteBody(v.responseText), 'text') ?? '').isNotEmpty),
    for (final o in p.options)
      if (o.isOtherOption) ...o.votes.where((v) => (v.responseText ?? '').isNotEmpty),
  ]..sort((a, b) => b.votedAt.compareTo(a.votedAt));
  return out;
}

String answerText(PollVote v) {
  final b = voteBody(v.responseText) ?? '';
  return responseValue(b, 'text') ?? b;
}

// ─────────────────────────────── Questionnaire ──────────────────────────────

@immutable
class Question {
  const Question({required this.text, this.kind = 'single', this.choices = const [], this.min = 1, this.max = 5, this.required = false});
  final String text;

  /// single, multi, text, scale, yesno
  final String kind;
  final List<String> choices;
  final int min;
  final int max;
  final bool required;

  factory Question.fromJson(Object? j) {
    if (j is! Map) return const Question(text: '');
    return Question(
      text: '${j['q'] ?? ''}',
      kind: '${j['kind'] ?? 'single'}',
      choices: [for (final c in (j['choices'] as List? ?? const [])) '$c'],
      min: (j['min'] as num?)?.toInt() ?? 1,
      max: (j['max'] as num?)?.toInt() ?? 5,
      required: j['required'] == true,
    );
  }

  Map<String, Object?> toJson() => {
    'q': text,
    'kind': kind,
    if (choices.isNotEmpty) 'choices': choices,
    if (kind == 'scale') 'min': min,
    if (kind == 'scale') 'max': max,
    if (required) 'required': true,
  };

  List<String> get effectiveChoices => kind == 'yesno' ? const ['Yes', 'No'] : choices;
}

List<Question> questionsOf(PollView p) => [for (final q in (p.meta.config['questions'] as List? ?? const [])) Question.fromJson(q)];

/// Each voter's questionnaire answers: index → answer (String, List or num).
List<Map<String, dynamic>> questionnaireAnswers(PollView p) => [
  for (final v in p.answerOption?.votes ?? const <PollVote>[])
    if (responseValue(voteBody(v.responseText), 'ans') case final raw?)
      if (_tryJson(raw) case final Map<String, dynamic> m) m,
];

Object? _tryJson(String s) {
  try {
    return jsonDecode(s);
  } catch (_) {
    return null;
  }
}

// ─────────────────────────────── Tournament ─────────────────────────────────

/// A finished round: pairs of option ids with their vote counts.
@immutable
class BracketRound {
  const BracketRound(this.matches);
  final List<({String a, String? b, int va, int vb, String winner})> matches;

  factory BracketRound.fromJson(Object? j) => BracketRound([
    for (final m in (j is List ? j : const []))
      if (m is Map)
        (
          a: '${m['a']}',
          b: m['b'] as String?,
          va: (m['va'] as num?)?.toInt() ?? 0,
          vb: (m['vb'] as num?)?.toInt() ?? 0,
          winner: '${m['w']}',
        ),
  ]);
}

List<BracketRound> bracketHistory(PollView p) => [for (final r in (p.meta.f['bracket'] as List? ?? const [])) BracketRound.fromJson(r)];

/// Option ids still in the tournament, in seed order.
List<String> tournamentEntrants(PollView p) {
  final h = bracketHistory(p);
  if (h.isEmpty) return [for (final o in p.choices) o.id];
  return [for (final m in h.last.matches) m.winner];
}

/// This round's matchups. An odd entrant gets a bye.
List<(String, String?)> tournamentMatches(PollView p) {
  final e = tournamentEntrants(p);
  return [for (var i = 0; i < e.length; i += 2) (e[i], i + 1 < e.length ? e[i + 1] : null)];
}

String? tournamentChampion(PollView p) {
  final e = tournamentEntrants(p);
  return e.length == 1 && bracketHistory(p).isNotEmpty ? e.first : null;
}

// ─────────────────────────────── Categories ─────────────────────────────────

@immutable
class PollCategory {
  const PollCategory(this.id, this.en, this.es, this.color, {this.icon, this.emoji, this.description, this.banner, this.record});
  final String id;
  final String en;
  final String es;
  final int color;
  final IconData? icon;
  final String? emoji;
  final String? description;
  final String? banner;
  final TrackerRecord? record;
  bool get custom => record != null;
}

final builtinPollCategories = <PollCategory>[
  PollCategory('system', 'System decisions', 'Decisiones del sistema', 0xFF7E8CE0, icon: PhosphorIcons.usersThree()),
  PollCategory('daily', 'Daily life', 'Vida diaria', 0xFF5FB49C, icon: PhosphorIcons.sun()),
  PollCategory('food', 'Food & dining', 'Comida', 0xFFE39B5B, icon: PhosphorIcons.forkKnife()),
  PollCategory('school', 'School', 'Estudios', 0xFF6C8EBF, icon: PhosphorIcons.graduationCap()),
  PollCategory('activities', 'Extracurricular', 'Actividades', 0xFF59A14F, icon: PhosphorIcons.basketball()),
  PollCategory('entertainment', 'Entertainment', 'Entretenimiento', 0xFFD37295, icon: PhosphorIcons.filmSlate()),
  PollCategory('gaming', 'Gaming', 'Videojuegos', 0xFF8E7CC3, icon: PhosphorIcons.gameController()),
  PollCategory('relationships', 'Relationships', 'Relaciones', 0xFFE15759, icon: PhosphorIcons.heart()),
  PollCategory('communication', 'Communication', 'Comunicación', 0xFF4E9AC7, icon: PhosphorIcons.chatsCircle()),
  PollCategory('creative', 'Creative projects', 'Proyectos creativos', 0xFFB07AA1, icon: PhosphorIcons.palette()),
  PollCategory('shopping', 'Shopping', 'Compras', 0xFFEDC948, icon: PhosphorIcons.shoppingBag()),
  PollCategory('events', 'Events', 'Eventos', 0xFFF28E2B, icon: PhosphorIcons.confetti()),
  PollCategory('scheduling', 'Scheduling', 'Horarios', 0xFF76B7B2, icon: PhosphorIcons.calendarDots()),
  PollCategory('app', 'App preferences', 'Preferencias de la app', 0xFF9C9C9C, icon: PhosphorIcons.gearSix()),
  PollCategory('organization', 'System organization', 'Organización', 0xFF6B9AC4, icon: PhosphorIcons.treeStructure()),
  PollCategory('headspace', 'Headspace', 'Espacio interno', 0xFF9D7FD1, icon: PhosphorIcons.mountains()),
  PollCategory('goals', 'Goals', 'Metas', 0xFF4CAF7A, icon: PhosphorIcons.target()),
  PollCategory('habits', 'Habits', 'Hábitos', 0xFF3FA796, icon: PhosphorIcons.repeat()),
  PollCategory('feedback', 'Feedback', 'Opiniones', 0xFFC98B5A, icon: PhosphorIcons.chatCenteredText()),
  PollCategory('fun', 'Fun & random', 'Diversión', 0xFFFF9DA7, icon: PhosphorIcons.smileyWink()),
  PollCategory('serious', 'Serious discussions', 'Debates serios', 0xFF7F7F9F, icon: PhosphorIcons.scales()),
  PollCategory('suggestions', 'Suggestions', 'Sugerencias', 0xFFE0B458, icon: PhosphorIcons.lightbulb()),
];

/// Built-in categories (minus hidden ones) followed by custom ones.
List<PollCategory> pollCategories(List<TrackerRecord> customs, PollSettings s) => [
  for (final c in builtinPollCategories)
    if (!s.hiddenCategories.contains(c.id)) c,
  for (final r in customs)
    PollCategory(
      r.id,
      r.title,
      r.title,
      r.integer('color') ?? 0xFF8E7CC3,
      emoji: r.str('emoji'),
      description: r.str('desc'),
      banner: r.str('banner'),
      record: r,
    ),
];

PollCategory? categoryById(List<PollCategory> all, String? id) {
  if (id == null) return null;
  return all.where((c) => c.id == id).firstOrNull ??
      builtinPollCategories.where((c) => c.id == id).firstOrNull ??
      // Older polls stored free-text categories.
      PollCategory(id, id, id, 0xFF9C9C9C);
}

// ─────────────────────────────── Settings ───────────────────────────────────

enum PollTab { all, active, awaiting, mine, participated, scheduled, completed, saved, drafts, templates, archived }

(String, String) pollTabLabel(PollTab t) => switch (t) {
  PollTab.all => ('All polls', 'Todas'),
  PollTab.active => ('Active', 'Activas'),
  PollTab.awaiting => ('Awaiting my vote', 'Esperan mi voto'),
  PollTab.mine => ('My polls', 'Mis encuestas'),
  PollTab.participated => ('Participated', 'He votado'),
  PollTab.scheduled => ('Scheduled', 'Programadas'),
  PollTab.completed => ('Completed', 'Terminadas'),
  PollTab.saved => ('Saved', 'Guardadas'),
  PollTab.drafts => ('Drafts', 'Borradores'),
  PollTab.templates => ('Templates', 'Plantillas'),
  PollTab.archived => ('Archived', 'Archivadas'),
};

enum PollLayout { expanded, standard, compact, cover, grouped, timeline, calendar, minimal }

(String, String) pollLayoutLabel(PollLayout l) => switch (l) {
  PollLayout.expanded => ('Interactive cards', 'Tarjetas interactivas'),
  PollLayout.standard => ('Standard cards', 'Tarjetas'),
  PollLayout.compact => ('Compact list', 'Lista compacta'),
  PollLayout.cover => ('Cover cards', 'Con portada'),
  PollLayout.grouped => ('By category', 'Por categoría'),
  PollLayout.timeline => ('Timeline', 'Cronología'),
  PollLayout.calendar => ('Calendar', 'Calendario'),
  PollLayout.minimal => ('Text only', 'Solo texto'),
};

enum PollSort { recent, oldest, updated, closingSoon, mostVotes, mostComments, alphabetical, recentlyCompleted, custom }

(String, String) pollSortLabel(PollSort s) => switch (s) {
  PollSort.recent => ('Recently created', 'Más recientes'),
  PollSort.oldest => ('Oldest first', 'Más antiguas'),
  PollSort.updated => ('Recently updated', 'Actualizadas'),
  PollSort.closingSoon => ('Closing soon', 'Cierran pronto'),
  PollSort.mostVotes => ('Most votes', 'Más votos'),
  PollSort.mostComments => ('Most comments', 'Más comentarios'),
  PollSort.alphabetical => ('Alphabetical', 'Alfabético'),
  PollSort.recentlyCompleted => ('Recently completed', 'Terminadas hace poco'),
  PollSort.custom => ('Custom order', 'Orden propio'),
};

/// Information a poll card can show.
abstract final class CardField {
  static const creator = 'creator';
  static const cover = 'cover';
  static const description = 'description';
  static const category = 'category';
  static const tags = 'tags';
  static const type = 'type';
  static const status = 'status';
  static const created = 'created';
  static const closes = 'closes';
  static const remaining = 'remaining';
  static const votes = 'votes';
  static const options = 'options';
  static const participation = 'participation';
  static const comments = 'comments';
  static const reactions = 'reactions';
  static const anonymous = 'anonymous';
  static const leading = 'leading';
  static const eligibility = 'eligibility';
  static const myStatus = 'myStatus';
  static const media = 'media';

  static const all = [creator, cover, description, category, tags, type, status, created, closes, remaining, votes, options, participation, comments, reactions, anonymous, leading, eligibility, myStatus, media];
  static const defaults = [creator, cover, category, type, status, remaining, votes, options, comments, anonymous, leading, myStatus];

  static (String, String) label(String f) => switch (f) {
    creator => ('Creator', 'Autor'),
    cover => ('Cover image', 'Portada'),
    description => ('Description', 'Descripción'),
    category => ('Category', 'Categoría'),
    tags => ('Tags', 'Etiquetas'),
    type => ('Poll type', 'Tipo'),
    status => ('Status', 'Estado'),
    created => ('Created', 'Creada'),
    closes => ('Closing date', 'Cierre'),
    remaining => ('Time left', 'Tiempo restante'),
    votes => ('Votes', 'Votos'),
    options => ('Options', 'Opciones'),
    participation => ('Participation', 'Participación'),
    comments => ('Comments', 'Comentarios'),
    reactions => ('Reactions', 'Reacciones'),
    anonymous => ('Anonymous', 'Anónima'),
    leading => ('Leading option', 'Opción en cabeza'),
    eligibility => ('Who can vote', 'Quién vota'),
    myStatus => ('My vote', 'Mi voto'),
    media => ('Attachments', 'Adjuntos'),
    _ => (f, f),
  };
}

/// Notification events a user can turn on or off.
abstract final class PollNotice {
  static const newPoll = 'new';
  static const opening = 'opening';
  static const closingSoon = 'closingSoon';
  static const closing = 'closing';
  static const reply = 'reply';
  static const mention = 'mention';
  static const results = 'results';
  static const followUp = 'followUp';
  static const review = 'review';
  static const optionChange = 'options';
  static const all = [newPoll, opening, closingSoon, closing, reply, mention, results, followUp, review, optionChange];

  static (String, String) label(String n) => switch (n) {
    newPoll => ('New poll I can vote in', 'Nueva encuesta en la que puedo votar'),
    opening => ('A scheduled poll opens', 'Abre una encuesta programada'),
    closingSoon => ('A poll closes soon', 'Una encuesta cierra pronto'),
    closing => ('A poll closes', 'Una encuesta cierra'),
    reply => ('New discussion reply', 'Nueva respuesta en el debate'),
    mention => ('Someone mentions me', 'Alguien me menciona'),
    results => ('Results are announced', 'Se anuncian resultados'),
    followUp => ('A follow-up poll starts', 'Empieza una encuesta de seguimiento'),
    review => ('A decision review is due', 'Toca revisar una decisión'),
    optionChange => ('A poll’s options change', 'Cambian las opciones'),
    _ => (n, n),
  };
}

/// Per-device-and-synced preferences for the Polls hub.
class PollSettings {
  PollSettings(this.record) : f = record?.fields ?? const {};
  final TrackerRecord? record;
  final Map<String, dynamic> f;

  List<String> _strings(String k) => [for (final x in (f[k] as List? ?? const [])) '$x'];
  String? _str(String k) => f[k] is String && (f[k] as String).isNotEmpty ? f[k] as String : null;

  String? get subtitle => _str('subtitle');

  /// Tabs in display order, hidden ones removed.
  List<PollTab> get tabs {
    final order = _strings('tabs');
    final hidden = hiddenTabs;
    final out = <PollTab>[
      for (final id in order)
        ?PollTab.values.where((t) => t.name == id).firstOrNull,
    ];
    for (final t in PollTab.values) {
      if (!out.contains(t)) out.add(t);
    }
    return [for (final t in out) if (!hidden.contains(t.name)) t];
  }

  List<PollTab> get allTabsOrdered {
    final order = _strings('tabs');
    final out = <PollTab>[
      for (final id in order)
        ?PollTab.values.where((t) => t.name == id).firstOrNull,
    ];
    for (final t in PollTab.values) {
      if (!out.contains(t)) out.add(t);
    }
    return out;
  }

  Set<String> get hiddenTabs => _strings('hiddenTabs').toSet();
  List<String> get shortcuts => f.containsKey('shortcuts') ? _strings('shortcuts') : PollFormats.defaultShortcuts;
  bool get showCreate => f['showCreate'] != false;
  PollLayout get layout => PollLayout.values.where((l) => l.name == f['layout']).firstOrNull ?? PollLayout.expanded;
  PollSort get sort => PollSort.values.where((l) => l.name == f['sort']).firstOrNull ?? PollSort.recent;
  Set<String> get cardFields => f.containsKey('cardFields') ? _strings('cardFields').toSet() : CardField.defaults.toSet();

  /// compact, comfortable, roomy
  String get cardSize => _str('cardSize') ?? 'comfortable';
  double get spacing => (f['spacing'] as num?)?.toDouble() ?? 10;
  double? get radius => (f['radius'] as num?)?.toDouble();
  bool get showCovers => f['showCovers'] != false;

  /// left, top
  String get coverPosition => _str('coverPos') ?? 'left';

  /// tinted, plain, accent
  String get cardBackground => _str('cardBg') ?? 'tinted';

  /// rounded, thin, segmented
  String get barStyle => _str('barStyle') ?? 'rounded';

  /// bars, columns, donut
  String get chart => _str('chart') ?? 'bars';

  /// full, reduced, off
  String get animations => _str('animations') ?? 'full';

  /// pill, dot, text
  String get statusStyle => _str('statusStyle') ?? 'pill';

  /// large, compact
  String get headerLayout => _str('header') ?? 'large';
  bool get useOptionColors => f['optionColors'] != false;
  bool get useCategoryColors => f['categoryColors'] != false;
  Set<String> get hiddenCategories => _strings('hiddenCategories').toSet();
  List<String> get customOrder => _strings('order');
  List<Map<String, dynamic>> get savedFilters => [
    for (final x in (f['filters'] as List? ?? const []))
      if (x is Map) Map<String, dynamic>.from(x),
  ];

  bool notice(String n) => f['notice_$n'] != false;
  int get closingSoonHours => (f['closingSoonHours'] as num?)?.toInt() ?? 24;
  int? get quietStart => (f['quietStart'] as num?)?.toInt();
  int? get quietEnd => (f['quietEnd'] as num?)?.toInt();
  bool get notifySilently => f['silent'] == true;

  /// Members who turned poll notifications off for themselves.
  Set<String> get mutedMembers => _strings('mutedMembers').toSet();
  bool get calendarVisible => f['calendar'] != false;
  bool get widgetShowTitles => f['widgetTitles'] == true;
  bool get profileSection => f['profileSection'] != false;
  bool get homeCard => f['homeCard'] != false;
}

// ─────────────────────────────── Filters ────────────────────────────────────

/// A search/filter combination (saveable).
class PollFilter {
  PollFilter([Map<String, dynamic>? m]) : m = {...?m};
  final Map<String, dynamic> m;

  String get query => '${m['q'] ?? ''}';
  Set<String> _set(String k) => {for (final x in (m[k] as List? ?? const [])) '$x'};
  Set<String> get statuses => _set('status');
  Set<String> get types => _set('types');
  Set<String> get categories => _set('cats');
  Set<String> get collections => _set('cols');
  Set<String> get creators => _set('creators');
  Set<String> get decisions => _set('decisions');
  String? get participation => m['part'] as String?; // voted, notVoted
  bool get anonymous => m['anon'] == true;
  bool get saved => m['saved'] == true;
  bool get pinned => m['pinned'] == true;
  bool get scheduled => m['scheduled'] == true;
  bool get recurring => m['recurring'] == true;
  DateTime? get createdFrom => DateTime.tryParse('${m['cFrom'] ?? ''}');
  DateTime? get createdTo => DateTime.tryParse('${m['cTo'] ?? ''}');
  DateTime? get closesFrom => DateTime.tryParse('${m['xFrom'] ?? ''}');
  DateTime? get closesTo => DateTime.tryParse('${m['xTo'] ?? ''}');

  bool get isEmpty => m.entries.every((e) => e.key == 'name' || e.value == null || e.value == false || (e.value is List && (e.value as List).isEmpty) || e.value == '');
  int get activeCount => m.entries.where((e) => e.key != 'q' && e.key != 'name' && !(e.value == null || e.value == false || (e.value is List && (e.value as List).isEmpty) || e.value == '')).length;

  PollFilter copyWith(String key, Object? value) => PollFilter({...m, key: value});
}

String pollStatusId(PollView p, DateTime now) => p.meta.archived ? 'archived' : p.status(now).name;

/// Applies [f] to [polls]. [key] gives the current voter key for a poll.
List<PollView> applyFilter(
  List<PollView> polls,
  PollFilter f, {
  required DateTime now,
  required String Function(PollView) key,
  required String? me,
  List<TrackerRecord> comments = const [],
}) {
  final q = f.query.trim().toLowerCase();
  final commentText = <String, String>{};
  if (q.isNotEmpty) {
    for (final c in comments) {
      if (c.parentId == null || c.flag('anon')) continue;
      commentText[c.parentId!] = '${commentText[c.parentId!] ?? ''} ${c.title.toLowerCase()}';
    }
  }
  return [
    for (final p in polls)
      if (q.isEmpty ||
          p.title.toLowerCase().contains(q) ||
          (p.description ?? '').toLowerCase().contains(q) ||
          (p.meta.category ?? '').toLowerCase().contains(q) ||
          p.meta.tags.any((t) => t.toLowerCase().contains(q)) ||
          p.options.any((o) => o.text.toLowerCase().contains(q)) ||
          (commentText[p.id] ?? '').contains(q))
        if (f.statuses.isEmpty || f.statuses.contains(pollStatusId(p, now)))
          if (f.types.isEmpty || f.types.contains(p.format))
            if (f.categories.isEmpty || f.categories.contains(p.meta.category))
              if (f.collections.isEmpty || p.meta.collections.any(f.collections.contains))
                if (f.creators.isEmpty || f.creators.contains(p.meta.creator))
                  if (f.decisions.isEmpty || f.decisions.contains(p.meta.decision))
                    if (f.participation == null || (f.participation == 'voted') == p.hasVoted(key(p)))
                      if (!f.anonymous || p.isAnonymous)
                        if (!f.saved || (me != null && p.meta.savedBy.contains(me)) || p.meta.savedBy.contains('_'))
                          if (!f.pinned || p.meta.pinned)
                            if (!f.scheduled || p.status(now) == PollStatus.scheduled)
                              if (!f.recurring || p.meta.repeat != null)
                                if (f.createdFrom == null || !p.poll.createdAt.isBefore(f.createdFrom!))
                                  if (f.createdTo == null || p.poll.createdAt.isBefore(f.createdTo!.add(const Duration(days: 1))))
                                    if (f.closesFrom == null || (p.closesAt != null && !p.closesAt!.isBefore(f.closesFrom!)))
                                      if (f.closesTo == null || (p.closesAt != null && p.closesAt!.isBefore(f.closesTo!.add(const Duration(days: 1)))))
                                        p,
  ];
}

List<PollView> sortPolls(List<PollView> polls, PollSort s, {required DateTime now, List<String> customOrder = const []}) {
  final out = [...polls];
  int closing(PollView p) => p.closesAt == null || !p.isOpen(now) ? 1 << 62 : p.closesAt!.millisecondsSinceEpoch;
  switch (s) {
    case PollSort.recent:
      out.sort((a, b) => b.poll.createdAt.compareTo(a.poll.createdAt));
    case PollSort.oldest:
      out.sort((a, b) => a.poll.createdAt.compareTo(b.poll.createdAt));
    case PollSort.updated:
      out.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    case PollSort.closingSoon:
      out.sort((a, b) => closing(a).compareTo(closing(b)));
    case PollSort.mostVotes:
      out.sort((a, b) => b.voters.length.compareTo(a.voters.length));
    case PollSort.mostComments:
      out.sort((a, b) => b.commentCount.compareTo(a.commentCount));
    case PollSort.alphabetical:
      out.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    case PollSort.recentlyCompleted:
      final far = DateTime(1970);
      out.sort((a, b) => (b.finishedAt(now) ?? far).compareTo(a.finishedAt(now) ?? far));
    case PollSort.custom:
      int idx(PollView p) {
        final i = customOrder.indexOf(p.id);
        return i < 0 ? 1 << 30 : i;
      }
      out.sort((a, b) {
        final c = idx(a).compareTo(idx(b));
        return c != 0 ? c : b.poll.createdAt.compareTo(a.poll.createdAt);
      });
  }
  // Pinned polls stay on top.
  final pinned = [for (final p in out) if (p.meta.pinned) p];
  return [...pinned, for (final p in out) if (!p.meta.pinned) p];
}

// ─────────────────────────────── Recurrence ─────────────────────────────────

/// When the next copy of a repeating poll should open, from [from].
DateTime? nextOccurrence(String? repeat, DateTime from) {
  switch (repeat) {
    case 'daily':
      return from.add(const Duration(days: 1));
    case 'weekly':
      return from.add(const Duration(days: 7));
    case 'monthly':
      final m = from.month == 12 ? 1 : from.month + 1;
      final y = from.month == 12 ? from.year + 1 : from.year;
      final last = DateTime(y, m + 1, 0).day;
      return DateTime(y, m, math.min(from.day, last), from.hour, from.minute);
    default:
      if (repeat != null && repeat.startsWith('every:')) {
        final d = int.tryParse(repeat.substring(6));
        if (d != null && d > 0) return from.add(Duration(days: d));
      }
      return null;
  }
}

(String, String) repeatLabel(String? r) => switch (r) {
  null => ('Doesn’t repeat', 'No se repite'),
  'daily' => ('Every day', 'Cada día'),
  'weekly' => ('Every week', 'Cada semana'),
  'monthly' => ('Every month', 'Cada mes'),
  _ when r.startsWith('every:') => ('Every ${r.substring(6)} days', 'Cada ${r.substring(6)} días'),
  _ => (r, r),
};
