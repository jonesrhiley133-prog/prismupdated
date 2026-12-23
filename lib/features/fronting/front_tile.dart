import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/domain/models/fronting_session.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/system_settings.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/fronting/widgets/quick_front_section.dart' show quickFrontCandidateMembersProvider;
import 'package:prism_plurality/features/home_widgets/services/home_widget_controller.dart' show homeWidgetPlatformProvider;
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/settings/providers/settings_providers.dart';

/// The most people the tile's list shows (it scrolls past that on most
/// phones anyway).
const frontTileMax = 10;

/// What the Quick Settings tile shows: who's fronting, and who to offer
/// when it's tapped (current fronters, then recent and frequent ones).
Map<String, Object?> frontTileSnapshot({
  required List<FrontingSession> active,
  required List<Member> candidates,
  required Map<String, Member> byId,
  required bool replace,
  required bool spanish,
}) {
  final fronting = [
    for (final s in [...active.where((s) => !s.isSleep)]..sort((a, b) => b.startTime.compareTo(a.startTime)))
      if (s.memberId != null && byId[s.memberId] != null) byId[s.memberId]!,
  ];
  final frontIds = {for (final m in fronting) m.id};
  final seen = <String>{};
  final offer = <Member>[
    for (final m in [...fronting, ...candidates])
      if (m.isActive && seen.add(m.id)) m,
  ].take(frontTileMax);
  String es(String en, String sp) => spanish ? sp : en;
  return {
    'label': es('Fronting', 'Al frente'),
    'title': es('Who\'s fronting?', '¿Quién está al frente?'),
    'more': es('Everyone…', 'Todos…'),
    'nobody': es('Nobody logged', 'Nadie registrado'),
    'fronting': fronting.map((m) => m.name).join(', '),
    'replace': replace,
    'members': [
      for (final m in offer)
        {'id': m.id, 'name': m.name, if (m.emoji.isNotEmpty && m.emoji != '❔') 'emoji': m.emoji, 'fronting': frontIds.contains(m.id)},
    ],
  };
}

/// A switch picked on the tile. [atMs] is when it was tapped: switches
/// queued while Prism was closed keep their real time (if it's within the
/// last day; otherwise "now" is safer).
Future<void> runTileFront(Ref ref, String memberId, int? atMs, {DateTime? now}) async {
  final t = now ?? DateTime.now();
  var at = atMs == null ? null : DateTime.fromMillisecondsSinceEpoch(atMs);
  if (at == null || at.isAfter(t) || t.difference(at) > const Duration(hours: 24)) at = null;
  final active = ref.read(activeSessionsProvider).value ?? const <FrontingSession>[];
  final fronting = active.any((s) => s.memberId == memberId && !s.isSleep);
  final n = ref.read(frontingNotifierProvider.notifier);
  if (ref.read(quickFrontDefaultBehaviorProvider) == FrontStartBehavior.replace) {
    if (fronting && active.where((s) => !s.isSleep).length == 1) return;
    await n.replaceFronting([memberId], startTime: at);
  } else if (!fronting) {
    await n.startFronting([memberId], startTime: at);
  }
}

/// Keep alive from the app root (Android): keeps the tile's text current.
final frontTileSyncProvider = Provider<void>((ref) {
  final platform = ref.watch(homeWidgetPlatformProvider);
  if (!platform.isSupported) return;
  final active = ref.watch(activeSessionsProvider).value;
  final members = ref.watch(allMembersProvider).value;
  if (active == null || members == null) return;
  final candidates = ref.watch(quickFrontCandidateMembersProvider).value ?? const <Member>[];
  final snapshot = frontTileSnapshot(
    active: active,
    candidates: candidates,
    byId: {for (final m in members) m.id: m},
    replace: ref.watch(quickFrontDefaultBehaviorProvider) == FrontStartBehavior.replace,
    spanish: ui.PlatformDispatcher.instance.locale.languageCode == 'es',
  );
  final t = Timer(const Duration(milliseconds: 500), () => platform.updateFrontTile(jsonEncode(snapshot)));
  ref.onDispose(t.cancel);
});
