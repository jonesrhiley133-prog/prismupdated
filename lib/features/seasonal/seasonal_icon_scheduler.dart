import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/core/app_icon/app_icon.dart';
import 'package:prism_plurality/core/app_icon/icon_catalog.dart';
import 'package:prism_plurality/features/seasonal/seasonal_models.dart';
import 'package:prism_plurality/features/seasonal/seasonal_providers.dart';

/// Switches to a seasonal icon while a holiday is showing, and back again
/// after, but only when the person turned this on in the icon gallery.
/// Seasonal decorations never touch the icon otherwise.
class SeasonalIconScheduler extends ConsumerStatefulWidget {
  const SeasonalIconScheduler({super.key, required this.child});
  final Widget child;
  @override
  ConsumerState<SeasonalIconScheduler> createState() =>
      _SeasonalIconSchedulerState();
}

class _SeasonalIconSchedulerState extends ConsumerState<SeasonalIconScheduler> {

  /// The seasonal design for [v], if it belongs to a holiday or season.
  static IconDesign? designFor(SeasonalVariation? v) {
    if (v == null) return null;
    final list = seasonalIconDesigns(v.collectionId);
    return list.isEmpty ? null : list[v.index % list.length];
  }

  Future<void> _sync(SeasonalVariation? v) async {
    if (!appIconSupported) return;
    final svc = ref.read(appIconServiceProvider);
    final first = await _firstRun();
    if (!await svc.autoSeasonal()) return;
    final d = designFor(v);
    var handled = await seasonalIconHandled();
    final icons = ref.read(appIconProvider.notifier);
    // First run after this update: older versions re-applied the holiday
    // icon at every start. Treat the current holiday as already handled so
    // an icon the person picked since isn't replaced again.
    if (d != null && handled == null && first) {
      final cur = await svc.current();
      handled = cur.startsWith('seas_') ? cur : d.id;
      await _setHandled(handled);
      return;
    }
    if (d != null) {
      // Apply each holiday's icon once. If the person then picks another
      // icon (or Prism restarts), their choice stays.
      if (handled == d.id) return;
      if (await icons.select(d.id, remember: false)) {
        await _setHandled(d.id);
      }
      return;
    }
    if (handled == null) return;
    await _setHandled(null);
    // The holiday is over: put the person's own icon back, but only if the
    // seasonal icon Prism chose is still the one in use.
    await revertSeasonalIcon(ref, onlyIf: handled);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync(ref.read(activeSeasonProvider)?.variation);
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(
      activeSeasonProvider.select((a) => a?.variation?.id),
      (_, _) => _sync(ref.read(activeSeasonProvider)?.variation),
    );
    return widget.child;
  }
}

const _handledKey = 'prism.appIcon.seasonHandled';
const _migratedKey = 'prism.appIcon.seasonHandledV2';

Future<bool> _firstRun() async {
  try {
    final p = await SharedPreferences.getInstance();
    if (p.getBool(_migratedKey) ?? false) return false;
    await p.setBool(_migratedKey, true);
    return true;
  } catch (_) {
    return false;
  }
}

/// The seasonal icon Prism last switched to by itself, if it's still on.
Future<String?> seasonalIconHandled() async {
  try {
    final v = (await SharedPreferences.getInstance()).getString(_handledKey);
    return v == null || v.isEmpty ? null : v;
  } catch (_) {
    return null;
  }
}

Future<void> _setHandled(String? id) async {
  try {
    final p = await SharedPreferences.getInstance();
    if (id == null) {
      await p.remove(_handledKey);
    } else {
      await p.setString(_handledKey, id);
    }
  } catch (_) {}
}

/// Goes back to the icon the person picked, if the icon in use is the
/// seasonal one Prism chose ([onlyIf]; defaults to the stored one).
Future<void> revertSeasonalIcon(WidgetRef ref, {String? onlyIf}) async {
  final svc = ref.read(appIconServiceProvider);
  final auto = onlyIf ?? await seasonalIconHandled();
  if (onlyIf == null) await _setHandled(null);
  if (auto == null) return;
  if (await svc.current() != auto) return;
  final back = await svc.chosen();
  if (back == 'custom' || back == auto) return;
  await ref.read(appIconProvider.notifier).select(back, remember: false);
}
