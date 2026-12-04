import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/member_group.dart';
import 'package:prism_plurality/features/members/providers/member_groups_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/members/studio/profile_config.dart';
import 'package:prism_plurality/features/members/utils/group_tree_utils.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

const _uuid = Uuid();

/// A member's name as the person prefers to see it (display or canonical).
String groupMemberName(WidgetRef ref, Member m) => m.effectiveName(
  preferDisplayName: ref.watch(memberNamePreferDisplayProvider),
);

// ───────────────────────── Per-group metadata ─────────────────────────

/// A pinned note on a group profile.
class GroupNote {
  const GroupNote(this.id, this.text, this.at);
  final String id;
  final String text;
  final DateTime at;
  Map<String, Object?> toJson() => {
    'id': id,
    'text': text,
    'at': at.toIso8601String(),
  };
  static GroupNote? fromJson(Object? j) {
    if (j is! Map || j['text'] is! String) return null;
    return GroupNote(
      '${j['id'] ?? j['text'].hashCode}',
      j['text'] as String,
      DateTime.tryParse('${j['at']}') ?? DateTime(2000),
    );
  }
}

/// Profile fields a smart rule can read. Only text the person typed into a
/// profile is compared — nothing is inferred.
const groupRuleFields = [
  'roles',
  'internalRoles',
  'pronouns',
  'gender',
  'species',
  'origin',
  'hobbies',
  'likes',
  'favMusic',
  'favMedia',
  'favColors',
  'favFoods',
  'communication',
  'tags',
];

String groupRuleFieldLabel(BuildContext c, String k) => switch (k) {
  'roles' => tr(c, 'Profile roles', 'Roles del perfil'),
  'pronouns' => tr(c, 'Pronouns', 'Pronombres'),
  _ => fieldLabel(c, k, const {}),
};

/// Optional automatic membership: members whose [field] contains (or equals)
/// [value] join the group.
class GroupRule {
  const GroupRule({
    required this.field,
    required this.value,
    this.exact = false,
  });
  final String field;
  final String value;
  final bool exact;

  Map<String, Object?> toJson() => {
    'field': field,
    'value': value,
    'exact': exact,
  };
  static GroupRule? fromJson(Object? j) {
    if (j is! Map || j['field'] is! String || j['value'] is! String) {
      return null;
    }
    return GroupRule(
      field: j['field'] as String,
      value: j['value'] as String,
      exact: j['exact'] == true,
    );
  }

  /// Text values a member has for [field].
  static List<String> valuesOf(Member m, ProfileConfig? cfg, String field) {
    final out = <String>[];
    void add(Object? v) {
      if (v is String && v.trim().isNotEmpty) out.add(v.trim());
      if (v is List) {
        for (final x in v) {
          add(x is Map ? (x['name'] ?? x['text'] ?? x['value']) : x);
        }
      }
      if (v is Map) add(v['name'] ?? v['text'] ?? v['value']);
    }

    if (field == 'pronouns') add(m.pronouns);
    if (cfg != null) {
      if (field == 'roles') {
        for (final r in cfg.roles) {
          add(r.name);
        }
      } else if (field == 'pronouns') {
        add(cfg.data['pronounSets']);
      } else {
        add(cfg.data[field]);
      }
    }
    return out;
  }

  bool matches(Member m, ProfileConfig? cfg) {
    final want = value.trim().toLowerCase();
    if (want.isEmpty) return false;
    for (final v in valuesOf(m, cfg, field)) {
      final have = v.toLowerCase();
      if (exact ? have == want : have.contains(want)) return true;
    }
    return false;
  }
}

/// Appearance, organisation and profile extras for one group. Stored on a
/// synced `group.meta` record so the group table itself is untouched.
class GroupMeta {
  const GroupMeta(this.groupId, [this.record]);
  final String groupId;
  final TrackerRecord? record;

  Map<String, Object?> get f => record?.fields ?? const {};
  T _get<T>(String k, T fallback) => f[k] is T ? f[k] as T : fallback;
  List<String> _list(String k) => [
    for (final x in (f[k] as List?) ?? const [])
      if (x is String && x.trim().isNotEmpty) x,
  ];

  bool get pinned => _get('pinned', false);
  bool get archived => _get('archived', false);
  List<String> get tags => _list('tags');
  List<String> get labels => _list('labels');

  // Banner.
  String? get banner => f['banner'] as String?;
  double get bannerAlign => (f['bannerAlign'] as num?)?.toDouble() ?? 0;
  double get bannerOpacity => (f['bannerOpacity'] as num?)?.toDouble() ?? 1;
  double get bannerHeight => (f['bannerHeight'] as num?)?.toDouble() ?? 72;

  // Icon: an image, an emoji or a built-in icon (else the group's own
  // emoji or picture).
  String? get iconMedia => f['iconMedia'] as String?;
  String? get iconEmoji => f['iconEmoji'] as String?;
  String? get iconSymbol => f['iconSymbol'] as String?;

  int? get accent => (f['accent'] as num?)?.toInt();
  int? get textColor => (f['textColor'] as num?)?.toInt();
  String? get font => f['font'] as String?;

  bool get showAvatars => _get('showAvatars', true);
  bool get showMemberCount => _get('showMemberCount', true);
  bool get showSubCount => _get('showSubCount', true);

  /// Take banner, colours and font from the parent group when unset here.
  bool get inherit => _get('inherit', false);

  List<GroupNote> get notes => [
    for (final n in (f['notes'] as List?) ?? const []) ?GroupNote.fromJson(n),
  ];
  List<(String, String)> get customFields => [
    for (final x in (f['fields'] as List?) ?? const [])
      if (x is Map && x['label'] is String)
        (x['label'] as String, '${x['value'] ?? ''}'),
  ];
  List<String> get related => _list('related');
  String? get scrapbook => f['scrapbook'] as String?;

  GroupRule? get rule => GroupRule.fromJson(f['rule']);
  bool get ruleAuto => _get('ruleAuto', false);
  List<String> get ruleAdded => _list('ruleAdded');
  List<String> get ruleExcluded => _list('ruleExcluded');
}

/// Everything about how a group looks, after inheritance.
class GroupLook {
  const GroupLook({
    this.banner,
    this.bannerAlign = 0,
    this.bannerOpacity = 1,
    this.bannerHeight = 72,
    this.accent,
    this.textColor,
    this.font,
  });
  final String? banner;
  final double bannerAlign, bannerOpacity, bannerHeight;
  final Color? accent;
  final Color? textColor;
  final String? font;
}

/// All group metadata by group id.
final groupMetaMapProvider = Provider<Map<String, GroupMeta>>((ref) {
  final rows =
      ref.watch(trackerKindProvider(TrackerKind.groupMeta)).value ??
      const <TrackerRecord>[];
  final out = <String, GroupMeta>{};
  // Oldest first so a duplicate from a sync race never hides the original.
  final sorted = [...rows]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  for (final r in sorted) {
    final id = r.str('groupId');
    if (id != null) out.putIfAbsent(id, () => GroupMeta(id, r));
  }
  return out;
});

final groupMetaProvider = Provider.family<GroupMeta, String>(
  (ref, id) => ref.watch(groupMetaMapProvider)[id] ?? GroupMeta(id),
);

Color? groupColorOf(MemberGroup g) {
  final hex = (g.colorHex ?? '').trim();
  if (hex.isEmpty) return null;
  final h = hex.replaceFirst('#', '');
  final v = int.tryParse(h.length == 6 ? 'FF$h' : h, radix: 16);
  return v == null ? null : Color(v);
}

/// Resolved look for a group, following "inherit" up the parents.
final groupLookProvider = Provider.family<GroupLook, String>((ref, id) {
  final metas = ref.watch(groupMetaMapProvider);
  final groups = {
    for (final g in ref.watch(allGroupsProvider).value ?? const <MemberGroup>[])
      g.id: g,
  };
  GroupMeta meta(String gid) => metas[gid] ?? GroupMeta(gid);
  final chain = <String>[id];
  final seen = {id};
  var cur = groups[id];
  while (cur != null && meta(cur.id).inherit && cur.parentGroupId != null) {
    final p = cur.parentGroupId!;
    if (!seen.add(p)) break;
    chain.add(p);
    cur = groups[p];
  }
  T? first<T>(T? Function(GroupMeta m) pick) {
    for (final gid in chain) {
      final v = pick(meta(gid));
      if (v != null) return v;
    }
    return null;
  }

  final bannerFrom = chain.firstWhere(
    (gid) => meta(gid).banner != null,
    orElse: () => id,
  );
  final bm = meta(bannerFrom);
  Color? groupColor() {
    for (final gid in chain) {
      if (groups[gid] case final g?) {
        if (groupColorOf(g) case final c?) return c;
      }
    }
    return null;
  }

  return GroupLook(
    banner: bm.banner,
    bannerAlign: bm.bannerAlign,
    bannerOpacity: bm.bannerOpacity,
    bannerHeight: bm.bannerHeight,
    accent:
        first((m) => m.accent == null ? null : Color(m.accent!)) ??
        groupColor(),
    textColor: first((m) => m.textColor == null ? null : Color(m.textColor!)),
    font: first((m) => m.font),
  );
});

// ───────────────────────── Hub preferences (this device) ─────────────────────────

const groupLayouts = ['compact', 'comfortable', 'banner', 'grid', 'folder'];

class GroupHubPrefs {
  const GroupHubPrefs({
    this.collapsed = const {},
    this.layout = 'banner',
    this.showArchived = false,
    this.loaded = false,
  });
  final Set<String> collapsed;
  final String layout;
  final bool showArchived;
  final bool loaded;

  GroupHubPrefs copyWith({
    Set<String>? collapsed,
    String? layout,
    bool? showArchived,
  }) => GroupHubPrefs(
    collapsed: collapsed ?? this.collapsed,
    layout: layout ?? this.layout,
    showArchived: showArchived ?? this.showArchived,
    loaded: true,
  );

  Map<String, Object?> toJson() => {
    'collapsed': collapsed.toList(),
    'layout': layout,
    'showArchived': showArchived,
  };
}

/// Collapsed groups, layout and archive visibility, remembered between sessions.
class GroupHubPrefsNotifier extends Notifier<GroupHubPrefs> {
  static const key = 'prism.groups.hub.v1';

  @override
  GroupHubPrefs build() {
    _load();
    return const GroupHubPrefs();
  }

  Future<void> _load() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(key);
      if (raw == null) {
        state = state.copyWith();
        return;
      }
      final j = jsonDecode(raw) as Map;
      state = GroupHubPrefs(
        collapsed: {
          for (final x in (j['collapsed'] as List?) ?? const [])
            if (x is String) x,
        },
        layout: groupLayouts.contains(j['layout'])
            ? j['layout'] as String
            : 'banner',
        showArchived: j['showArchived'] == true,
        loaded: true,
      );
    } catch (_) {
      state = state.copyWith();
    }
  }

  Future<void> _save() async {
    try {
      await (await SharedPreferences.getInstance()).setString(
        key,
        jsonEncode(state.toJson()),
      );
    } catch (_) {}
  }

  void set(GroupHubPrefs p) {
    state = p;
    _save();
  }

  void toggle(String id) => set(
    state.copyWith(
      collapsed: state.collapsed.contains(id)
          ? ({...state.collapsed}..remove(id))
          : {...state.collapsed, id},
    ),
  );

  void collapseAll(Iterable<String> ids) =>
      set(state.copyWith(collapsed: ids.toSet()));
  void expandAll() => set(state.copyWith(collapsed: const {}));
}

final groupHubPrefsProvider =
    NotifierProvider<GroupHubPrefsNotifier, GroupHubPrefs>(
      GroupHubPrefsNotifier.new,
    );

// ───────────────────────── Derived data ─────────────────────────

/// Member ids directly in each group.
final groupDirectMembersProvider = Provider<Map<String, Set<String>>>((ref) {
  final out = <String, Set<String>>{};
  for (final e
      in ref.watch(allGroupEntriesProvider).value ?? const <dynamic>[]) {
    (out[e.groupId as String] ??= {}).add(e.memberId as String);
  }
  return out;
});

/// Groups each member belongs to (directly).
final memberGroupIdsProvider = Provider<Map<String, Set<String>>>((ref) {
  final out = <String, Set<String>>{};
  for (final e in ref.watch(groupDirectMembersProvider).entries) {
    for (final m in e.value) {
      (out[m] ??= {}).add(e.key);
    }
  }
  return out;
});

/// Visible members with no group at all.
final ungroupedMembersProvider = Provider<List<Member>>((ref) {
  final byMember = ref.watch(memberGroupIdsProvider);
  return [
    for (final m
        in ref.watch(userVisibleAllMemberListProvider).value ??
            const <Member>[])
      if (m.isActive && (byMember[m.id]?.isEmpty ?? true)) m,
  ];
});

/// Every tag used on any group, with how many groups use it.
final groupTagCountsProvider = Provider<Map<String, int>>((ref) {
  final out = <String, int>{};
  for (final m in ref.watch(groupMetaMapProvider).values) {
    for (final t in {...m.tags, ...m.labels}) {
      out[t] = (out[t] ?? 0) + 1;
    }
  }
  return out;
});

/// Members a group's smart rule would include right now.
final groupRuleMatchesProvider = Provider.family<List<Member>, String>((
  ref,
  groupId,
) {
  final rule = ref.watch(groupMetaProvider(groupId)).rule;
  if (rule == null) return const [];
  return [
    for (final m
        in ref.watch(userVisibleAllMemberListProvider).value ??
            const <Member>[])
      if (rule.matches(m, ref.watch(memberProfileProvider(m.id)))) m,
  ];
});

// ───────────────────────── Actions ─────────────────────────

class GroupsHubActions {
  GroupsHubActions(this.ref);
  final Ref ref;

  TrackerNotifier get _t => ref.read(trackerNotifierProvider.notifier);
  GroupNotifier get _g => ref.read(groupNotifierProvider.notifier);
  List<MemberGroup> get _groups =>
      ref.read(allGroupsProvider).value ?? const <MemberGroup>[];
  Map<String?, List<MemberGroup>> get _tree => ref.read(groupTreeProvider);

  /// Merges [changes] into a group's metadata (null removes a key).
  Future<void> saveMeta(String groupId, Map<String, Object?> changes) async {
    final m = ref.read(groupMetaMapProvider)[groupId];
    if (m?.record == null) {
      await _t.create(
        kind: TrackerKind.groupMeta,
        fields: {
          'groupId': groupId,
          for (final e in changes.entries)
            if (e.value != null) e.key: e.value,
        },
      );
    } else {
      await _t.save(m!.record!.withFields(changes));
    }
  }

  Future<void> deleteMeta(String groupId) async {
    final m = ref.read(groupMetaMapProvider)[groupId];
    if (m?.record != null) await _t.delete(m!.record!.id);
  }

  Future<void> togglePinned(String id) =>
      saveMeta(id, {'pinned': !ref.read(groupMetaProvider(id)).pinned});
  Future<void> setArchived(String id, bool v) =>
      saveMeta(id, {'archived': v, if (v) 'pinned': false});

  /// Creates a group and returns its id.
  Future<String> createGroup({
    required String name,
    String? parentId,
    String? emoji,
    String? colorHex,
    String? description,
    int? order,
  }) async {
    final id = _uuid.v4();
    final siblings = _tree[parentId] ?? const <MemberGroup>[];
    await _g.createGroup(
      MemberGroup(
        id: id,
        name: name,
        emoji: emoji,
        colorHex: colorHex,
        description: description,
        parentGroupId: parentId,
        displayOrder: order ?? siblings.length,
        createdAt: DateTime.now(),
      ),
    );
    return id;
  }

  /// Rebuilds a group with a new parent (freezed copyWith can't set null).
  MemberGroup _withParent(MemberGroup g, String? parent, int order) =>
      MemberGroup(
        id: g.id,
        name: g.name,
        description: g.description,
        colorHex: g.colorHex,
        emoji: g.emoji,
        avatarImageData: g.avatarImageData,
        displayOrder: order,
        parentGroupId: parent,
        groupType: g.groupType,
        filterRules: g.filterRules,
        createdAt: g.createdAt,
        sortState: g.sortState,
      );

  /// Whether [id] may be placed inside [newParent] (not itself or below).
  bool canMove(String id, String? newParent) {
    if (newParent == null) return true;
    if (newParent == id) return false;
    return !GroupTreeUtils.getDescendantGroupIds(id, _tree).contains(newParent);
  }

  /// Moves a group under [newParent] (null = top level) at [index] among
  /// its new siblings.
  Future<bool> moveGroup(String id, String? newParent, {int? index}) async {
    if (!canMove(id, newParent)) return false;
    final g = _groups.where((x) => x.id == id).firstOrNull;
    if (g == null) return false;
    final siblings = [
      for (final s in _tree[newParent] ?? const <MemberGroup>[])
        if (s.id != id) s,
    ];
    final at = (index ?? siblings.length).clamp(0, siblings.length);
    final moved = _withParent(g, newParent, at);
    if (g.parentGroupId != newParent) await _g.updateGroup(moved);
    final ordered = [...siblings]..insert(at, moved);
    await _g.reorderGroups(ordered);
    return true;
  }

  Future<void> addMembers(String groupId, Iterable<String> memberIds) async {
    final have = ref.read(groupDirectMembersProvider)[groupId] ?? const {};
    for (final m in memberIds) {
      if (!have.contains(m)) await _g.addMemberToGroup(groupId, m);
    }
  }

  Future<void> removeMembers(String groupId, Iterable<String> memberIds) async {
    final have = ref.read(groupDirectMembersProvider)[groupId] ?? const {};
    for (final m in memberIds) {
      if (have.contains(m)) await _g.removeMemberFromGroup(groupId, m);
    }
  }

  /// Moves members out of [from] into [to].
  Future<void> moveMembers(
    String from,
    String to,
    Iterable<String> memberIds,
  ) async {
    final ids = memberIds.toList();
    await addMembers(to, ids);
    await removeMembers(from, ids);
  }

  /// Copies a group (appearance, tags, notes; optionally members and
  /// subgroups). Returns the copy's id.
  Future<String> duplicateGroup(
    String id, {
    bool members = true,
    bool subgroups = true,
    String? parentOverride,
    bool rename = true,
  }) async {
    final g = _groups.firstWhere((x) => x.id == id);
    final copyId = _uuid.v4();
    final parent = parentOverride ?? g.parentGroupId;
    final siblings = _tree[parent] ?? const <MemberGroup>[];
    await _g.createGroup(
      MemberGroup(
        id: copyId,
        name: rename ? '${g.name} (copy)' : g.name,
        description: g.description,
        colorHex: g.colorHex,
        emoji: g.emoji,
        avatarImageData: g.avatarImageData,
        parentGroupId: parent,
        displayOrder: siblings.length,
        createdAt: DateTime.now(),
        sortState: g.sortState,
      ),
    );
    final meta = ref.read(groupMetaMapProvider)[id];
    if (meta?.record != null) {
      final f = Map<String, Object?>.of(meta!.f)
        ..remove('groupId')
        ..remove('ruleAdded')
        ..remove('ruleExcluded')
        ..remove('scrapbook')
        ..['pinned'] = false;
      await saveMeta(copyId, f);
    }
    if (members) {
      await addMembers(
        copyId,
        ref.read(groupDirectMembersProvider)[id] ?? const {},
      );
    }
    if (subgroups) {
      for (final c in _tree[id] ?? const <MemberGroup>[]) {
        await duplicateGroup(
          c.id,
          members: members,
          parentOverride: copyId,
          rename: false,
        );
      }
    }
    return copyId;
  }

  /// Merges [sourceId] into [targetId]: members, subgroups, tags and notes
  /// move over, then the source is removed.
  Future<void> mergeGroups(String sourceId, String targetId) async {
    if (sourceId == targetId) return;
    if (!canMove(sourceId, targetId) &&
        GroupTreeUtils.getDescendantGroupIds(
          sourceId,
          _tree,
        ).contains(targetId)) {
      throw ArgumentError('A group can’t be merged into its own subgroup.');
    }
    await addMembers(
      targetId,
      ref.read(groupDirectMembersProvider)[sourceId] ?? const {},
    );
    for (final c in [...?_tree[sourceId]]) {
      await moveGroup(c.id, targetId);
    }
    final src = ref.read(groupMetaProvider(sourceId));
    final dst = ref.read(groupMetaProvider(targetId));
    if (src.record != null) {
      await saveMeta(targetId, {
        'tags': {...dst.tags, ...src.tags}.toList(),
        'labels': {...dst.labels, ...src.labels}.toList(),
        'notes': [
          for (final n in [...dst.notes, ...src.notes]) n.toJson(),
        ],
        'fields': [
          for (final (l, v) in [...dst.customFields, ...src.customFields])
            {'label': l, 'value': v},
        ],
      });
      await deleteMeta(sourceId);
    }
    await _g.deleteGroup(sourceId);
  }

  /// Renames or removes a tag on every group.
  Future<void> renameTag(String from, String? to) async {
    for (final m in ref.read(groupMetaMapProvider).values) {
      if (!m.tags.contains(from) && !m.labels.contains(from)) continue;
      List<String> swap(List<String> l) => {
        for (final t in l)
          if (t != from)
            t
          else if (to != null && to.trim().isNotEmpty)
            to.trim(),
      }.toList();
      await saveMeta(m.groupId, {
        'tags': swap(m.tags),
        'labels': swap(m.labels),
      });
    }
  }

  // ── Smart rules ──

  /// Adds members matching the rule (skipping ones removed by hand) and
  /// remembers who was added so it can be undone. Returns how many joined.
  Future<int> applyRule(String groupId) async {
    final meta = ref.read(groupMetaProvider(groupId));
    if (meta.rule == null) return 0;
    final have = ref.read(groupDirectMembersProvider)[groupId] ?? const {};
    // Anyone the rule added before who is no longer here was removed by
    // hand: never add them back automatically.
    final excluded = {
      ...meta.ruleExcluded,
      for (final id in meta.ruleAdded)
        if (!have.contains(id)) id,
    };
    final add = [
      for (final m in ref.read(groupRuleMatchesProvider(groupId)))
        if (!have.contains(m.id) && !excluded.contains(m.id)) m.id,
    ];
    await addMembers(groupId, add);
    await saveMeta(groupId, {
      'ruleAdded': {
        for (final id in meta.ruleAdded)
          if (have.contains(id)) id,
        ...add,
      }.toList(),
      'ruleExcluded': excluded.toList(),
    });
    return add.length;
  }

  /// Removes everyone the rule added (members added by hand stay).
  Future<int> undoRule(String groupId) async {
    final meta = ref.read(groupMetaProvider(groupId));
    final ids = meta.ruleAdded;
    await removeMembers(groupId, ids);
    await saveMeta(groupId, {'ruleAdded': null});
    return ids.length;
  }

  /// Applies every rule that is set to stay in sync.
  Future<void> syncAutoRules() async {
    for (final m in ref.read(groupMetaMapProvider).values) {
      if (m.rule != null && m.ruleAuto && !m.archived) {
        await applyRule(m.groupId);
      }
    }
  }
}

final groupsHubActionsProvider = Provider<GroupsHubActions>(
  GroupsHubActions.new,
);
