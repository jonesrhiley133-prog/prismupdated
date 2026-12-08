import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/chat/providers/chat_providers.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';

/// Interactive messages ("cards").
///
/// A card message is an ordinary chat message whose content starts with a
/// token line `<card:TYPE:ID>` followed by plain fallback text. The card's
/// live state lives in a `chatplus.card` record with id ID, so interacting
/// updates the record in place instead of posting new messages. Versions of
/// Prism that don't know TYPE (or a newer schema) show the fallback text.
abstract final class ChatCardKind {
  static const card = 'chatplus.card';
}

/// Highest card schema version this build understands.
const cardSchemaVersion = 1;

/// Card types. The string value is stored in tokens and records, so never
/// rename one.
enum CardType {
  poll,
  checklist,
  decision,
  event,
  countdown,
  mood,
  note,
  announcement,
  quote,
  greeting,
  profile,
  compare,
  carousel,
  questionnaire,
  contact,
  memory,
  share,
  capsule,
  letter,
  activity,
  handover;

  static CardType? parse(String s) {
    for (final t in values) {
      if (t.name == s) return t;
    }
    return null;
  }
}

final cardTokenRe = RegExp(
  r'^<card:([a-z_]+):([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})>',
);

/// Builds a card message's content.
String cardContent(CardType type, String id, String fallback) =>
    '<card:${type.name}:$id>\n${fallback.trim()}';

/// Splits card content. Returns null for ordinary messages. [type] is the raw
/// name so unknown future types still parse.
({String type, String id, String fallback})? parseCardContent(String content) {
  final m = cardTokenRe.matchAsPrefix(content);
  if (m == null) return null;
  return (
    type: m.group(1)!,
    id: m.group(2)!,
    fallback: content.substring(m.end).trim(),
  );
}

/// Content with card tokens removed, for previews, search, copy and export.
String stripCardToken(String content) {
  final p = parseCardContent(content);
  return p == null ? content : p.fallback;
}

typedef Json = Map<String, dynamic>;

Json _map(Object? o) =>
    o is Map ? o.map((k, v) => MapEntry('$k', v)) : <String, dynamic>{};
List<Json> _maps(Object? o) => [
  if (o is List)
    for (final e in o)
      if (e is Map) _map(e),
];
List<String> _strs(Object? o) => [
  if (o is List)
    for (final e in o)
      if (e != null) '$e',
];

/// One interactive card's state.
class ChatCard {
  const ChatCard(this.record);
  final TrackerRecord record;

  String get id => record.id;
  String get typeName => record.str('type') ?? '';
  CardType? get type => CardType.parse(typeName);
  int get version => record.integer('v') ?? 1;
  bool get supported => type != null && version <= cardSchemaVersion;
  String get conversationId => record.str('conv') ?? '';
  String? get messageId => record.str('msg');
  String? get creatorId => record.str('by');
  Json get data => _map(record.fields['data']);
  String get title => '${data['title'] ?? ''}';
  bool get closed => data['closed'] == true;
  DateTime? get deadline => DateTime.tryParse('${data['deadline'] ?? ''}');
  List<Json> get history => _maps(data['history']);
}

final chatCardsProvider = Provider<Map<String, ChatCard>>((ref) {
  final rows =
      ref.watch(trackerKindProvider(ChatCardKind.card)).value ?? const [];
  return {for (final r in rows) r.id: ChatCard(r)};
});

final chatCardProvider = Provider.family<ChatCard?, String>(
  (ref, id) => ref.watch(chatCardsProvider.select((m) => m[id])),
);

// ── Pure helpers (tested) ────────────────────────────────────────────────────

Json _withHistory(Json d, String who, String action, [Object? detail]) => {
  ...d,
  'history': [
    ..._maps(d['history']),
    {
      'at': DateTime.now().toIso8601String(),
      'by': who,
      'action': action,
      'detail': ?detail,
    },
  ].reversed.take(200).toList().reversed.toList(),
};

/// Poll: options [{id,text}], votes {memberId: [optionId]}, multi.
abstract final class PollCard {
  static List<Json> options(Json d) => _maps(d['options']);
  static Map<String, List<String>> votes(Json d) => {
    for (final e in _map(d['votes']).entries) e.key: _strs(e.value),
  };
  static Map<String, int> tally(Json d) {
    final out = {for (final o in options(d)) '${o['id']}': 0};
    for (final v in votes(d).values) {
      for (final o in v) {
        if (out.containsKey(o)) out[o] = out[o]! + 1;
      }
    }
    return out;
  }

  static int voters(Json d) =>
      votes(d).values.where((v) => v.isNotEmpty).length;

  static Json vote(Json d, String member, String option) {
    final multi = d['multi'] == true;
    final all = votes(d);
    final mine = [...?all[member]];
    if (mine.contains(option)) {
      mine.remove(option);
    } else if (multi) {
      mine.add(option);
    } else {
      mine
        ..clear()
        ..add(option);
    }
    return {
      ...d,
      'votes': {...all, member: mine},
    };
  }

  /// Winning option ids (ties included); empty when nobody voted.
  static List<String> leaders(Json d) {
    final t = tally(d);
    final top = t.values.fold<int>(0, (a, b) => a > b ? a : b);
    if (top == 0) return const [];
    return [
      for (final e in t.entries)
        if (e.value == top) e.key,
    ];
  }
}

/// Checklist: items [{id,text,done,doneBy,doneAt,assignee,due,note,depth}].
abstract final class ChecklistCard {
  static List<Json> items(Json d) => _maps(d['items']);

  static ({int done, int total}) progress(Json d) {
    final it = items(d);
    return (done: it.where((i) => i['done'] == true).length, total: it.length);
  }

  static Json toggle(Json d, String itemId, String who) {
    var label = '';
    var nowDone = false;
    final next = [
      for (final i in items(d))
        if ('${i['id']}' == itemId)
          () {
            label = '${i['text']}';
            nowDone = i['done'] != true;
            return {
              ...i,
              'done': nowDone,
              'doneBy': nowDone ? who : null,
              'doneAt': nowDone ? DateTime.now().toIso8601String() : null,
            }..removeWhere((_, v) => v == null);
          }()
        else
          i,
    ];
    return _withHistory(
      {...d, 'items': next},
      who,
      nowDone ? 'done' : 'undone',
      label,
    );
  }

  static int _depth(Json i) => (i['depth'] as num?)?.toInt() ?? 0;

  /// End (exclusive) of the block starting at [start]: it and its children.
  static int _blockEnd(List<Json> it, int start) {
    final depth = _depth(it[start]);
    var end = start + 1;
    while (end < it.length && _depth(it[end]) > depth) {
      end++;
    }
    return end;
  }

  /// Moves an item and its deeper children past the neighbouring sibling
  /// (with that sibling's children) in the given direction.
  static Json moveBlock(Json d, int index, {required bool up}) {
    final it = items(d);
    if (index < 0 || index >= it.length) return d;
    final depth = _depth(it[index]);
    final end = _blockEnd(it, index);
    final block = it.sublist(index, end);
    if (up) {
      var prev = index - 1;
      while (prev >= 0 && _depth(it[prev]) > depth) {
        prev--;
      }
      if (prev < 0 || _depth(it[prev]) < depth) return d;
      it.removeRange(index, end);
      it.insertAll(prev, block);
    } else {
      if (end >= it.length || _depth(it[end]) < depth) return d;
      final nextEnd = _blockEnd(it, end);
      it.removeRange(index, end);
      it.insertAll(nextEnd - block.length, block);
    }
    return {...d, 'items': it};
  }
}

/// Decision: choices [{id,text,pros:[],cons:[]}], votes {member:[choice]},
/// suggestions [{by,text}], final (choice id), history.
abstract final class DecisionCard {
  static List<Json> choices(Json d) => _maps(d['choices']);
  static Json vote(Json d, String member, String choice) => _withHistory(
    PollCard.vote({...d, 'options': d['choices']}, member, choice)
      ..remove('options'),
    member,
    'vote',
    choice,
  );
  static Map<String, int> tally(Json d) =>
      PollCard.tally({...d, 'options': d['choices']});
  static Json decide(Json d, String who, String? choice) => _withHistory(
    {...d, 'final': choice, 'closed': choice != null}
      ..removeWhere((k, v) => k == 'final' && v == null),
    who,
    choice == null ? 'reopened' : 'decided',
    choice,
  );
  static Json suggest(Json d, String who, String text) => _withHistory(
    {
      ...d,
      'suggestions': [
        ..._maps(d['suggestions']),
        {'by': who, 'text': text},
      ],
    },
    who,
    'suggested',
    text,
  );
  static Json addPoint(Json d, String choice, bool pro, String text) => {
    ...d,
    'choices': [
      for (final c in choices(d))
        if ('${c['id']}' == choice)
          {
            ...c,
            pro ? 'pros' : 'cons': [..._strs(c[pro ? 'pros' : 'cons']), text],
          }
        else
          c,
    ],
  };
}

/// Responses keyed by member: RSVPs, mood check-ins, questionnaire answers.
abstract final class ResponsesCard {
  static Map<String, Json> responses(Json d) => {
    for (final e in _map(d['responses']).entries) e.key: _map(e.value),
  };
  static Json respond(Json d, String member, Json value) => {
    ...d,
    'responses': {...responses(d), member: value},
  };
  static Json clear(Json d, String member) => {
    ...d,
    'responses': {...responses(d)}..remove(member),
  };
  static Map<String, int> countBy(Json d, String key) {
    final out = <String, int>{};
    for (final r in responses(d).values) {
      final v = '${r[key] ?? ''}';
      if (v.isEmpty) continue;
      out[v] = (out[v] ?? 0) + 1;
    }
    return out;
  }
}

// ── Actions ──────────────────────────────────────────────────────────────────

class ChatCardActions {
  ChatCardActions(this.ref);
  final Ref ref;
  TrackerNotifier get _t => ref.read(trackerNotifierProvider.notifier);

  /// Creates the card record, then sends its message. Returns the card.
  Future<ChatCard> send({
    required String conversationId,
    required String authorId,
    required CardType type,
    required Json data,
    required String fallback,
    String? replyToId,
  }) async {
    final r = await _t.create(
      kind: ChatCardKind.card,
      title: '${data['title'] ?? type.name}',
      fields: {
        'type': type.name,
        'v': cardSchemaVersion,
        'conv': conversationId,
        'by': authorId,
        'data': data,
      },
    );
    final msgId = await ref
        .read(chatNotifierProvider.notifier)
        .sendMessage(
          conversationId: conversationId,
          content: cardContent(type, r.id, fallback),
          authorId: authorId,
          replyToId: replyToId,
        );
    final saved = r.withFields({'msg': msgId});
    await _t.save(saved);
    return ChatCard(saved);
  }

  Future<void> update(String cardId, Json Function(Json d) change) async {
    final c = ref.read(chatCardsProvider)[cardId];
    if (c == null) return;
    final next = change(c.data);
    await _t.save(
      c.record
          .withFields({'data': next})
          .copyWith(title: '${next['title'] ?? c.record.title}'),
    );
  }
}

final chatCardActionsProvider = Provider<ChatCardActions>(ChatCardActions.new);
