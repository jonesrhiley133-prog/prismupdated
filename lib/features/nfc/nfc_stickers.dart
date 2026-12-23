import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/domain/models/location.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/system_settings.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/fronting/providers/sleep_providers.dart';
import 'package:prism_plurality/features/fronting/views/add_front_session_sheet.dart';
import 'package:prism_plurality/features/headmates/headmate_tools.dart' show HmLabel, HmSheetBar;
import 'package:prism_plurality/features/journal/views/journal_editor_sheet.dart';
import 'package:prism_plurality/features/locations/providers/location_providers.dart';
import 'package:prism_plurality/features/lost_found/lost_data.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/mood/views/log_mood_sheet.dart';
import 'package:prism_plurality/features/settings/providers/settings_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/member_dropdown.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

/// Tracker kind for an NFC sticker: what tapping it does. The sticker
/// itself holds only `prismtag://t/<record id>`.
const nfcStickerKind = 'nfc.tag';

/// What a sticker can do: (key, English, Spanish, emoji).
const nfcActions = <(String, String, String, String)>[
  ('front', 'Log who’s fronting', 'Registrar quién está al frente', '🔄'),
  ('sleep', 'Start or end sleep', 'Empezar o terminar de dormir', '😴'),
  ('location', 'Check in to a place', 'Registrar un lugar', '📍'),
  ('lost', 'Note where something is', 'Anotar dónde está algo', '🔑'),
  ('mood', 'Log a mood', 'Registrar el ánimo', '🙂'),
  ('journal', 'Write in the journal', 'Escribir en el diario', '📓'),
  ('page', 'Open a page', 'Abrir una página', '📲'),
];

String nfcStickerUri(String id) => 'prismtag://t/$id';

class NfcSticker {
  const NfcSticker(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get name => record.title.trim().isEmpty ? '?' : record.title.trim();
  String get action => record.str('action') ?? 'front';

  /// A member, location, item or route, depending on [action].
  String? get target => record.str('target');

  /// For 'lost': where the thing is when this sticker is tapped.
  String? get place => record.str('place');
  int get taps => record.integer('taps') ?? 0;
  DateTime? get lastTap {
    final v = record.integer('lastTap');
    return v == null ? null : DateTime.fromMillisecondsSinceEpoch(v);
  }

  bool get written => record.flag('written');
}

final nfcStickersProvider = Provider<List<NfcSticker>>(
  (ref) => [for (final r in ref.watch(trackerKindProvider(nfcStickerKind)).value ?? const <TrackerRecord>[]) NfcSticker(r)]
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
);

/// Bridge to Android's NFC.
class NfcPlatform {
  const NfcPlatform();
  static const _ch = MethodChannel('com.prismplural.prism/nfc');
  bool get isSupported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<({bool supported, bool enabled})> status() async {
    if (!isSupported) return (supported: false, enabled: false);
    try {
      final m = await _ch.invokeMapMethod<String, Object?>('status');
      return (supported: m?['supported'] == true, enabled: m?['enabled'] == true);
    } catch (_) {
      return (supported: false, enabled: false);
    }
  }

  /// Waits for a sticker and writes [uri] to it. Returns 'ok', 'off',
  /// 'readonly', 'toosmall', 'unsupported', 'unsupported_tag', 'error' or
  /// 'cancelled'.
  Future<String> write(String uri) async {
    if (!isSupported) return 'unsupported';
    try {
      return await _ch.invokeMethod<String>('write', {'uri': uri}) ?? 'error';
    } catch (_) {
      return 'error';
    }
  }

  Future<void> cancel() async {
    if (!isSupported) return;
    try {
      await _ch.invokeMethod<bool>('cancel');
    } catch (_) {}
  }

  Future<void> openSettings() async {
    try {
      await _ch.invokeMethod<bool>('openSettings');
    } catch (_) {}
  }
}

final nfcPlatformProvider = Provider<NfcPlatform>((ref) => const NfcPlatform());

/// Pages a sticker can open: (route, English, Spanish).
List<(String, String, String)> nfcPages() => [
  (AppRoutePaths.home, 'Home', 'Inicio'),
  (AppRoutePaths.lostFound, 'Lost & found', 'Objetos perdidos'),
  (AppRoutePaths.wardrobe, 'Wardrobe', 'Armario'),
  (AppRoutePaths.care, 'Care', 'Cuidado'),
  (AppRoutePaths.medicalId, 'Medical ID', 'Ficha médica'),
  (AppRoutePaths.headmateTools, 'Headmate tools', 'Herramientas'),
  (AppRoutePaths.chat, 'Chat', 'Chat'),
  (AppRoutePaths.habits, 'Habits', 'Hábitos'),
  (AppRoutePaths.music, 'Music', 'Música'),
  (AppRoutePaths.journal, 'Journal', 'Diario'),
];

/// Runs sticker [id] (it was just tapped). [context] is Prism's root
/// context, for actions that open something.
Future<void> runNfcSticker(Ref ref, BuildContext context, String id) async {
  final s = ref.read(nfcStickersProvider).where((x) => x.id == id).firstOrNull;
  if (s == null) {
    PrismToast.error(context, message: tr(context, 'This sticker isn’t set up in Prism. Set it up again in NFC stickers.', 'Esta pegatina no está configurada. Vuelve a configurarla en Pegatinas NFC.'));
    return;
  }
  final n = ref.read(trackerNotifierProvider.notifier);
  unawaited(n.save(s.record.withFields({'taps': s.taps + 1, 'lastTap': DateTime.now().millisecondsSinceEpoch})));
  String? done;
  switch (s.action) {
    case 'front':
      final m = s.target;
      if (m == null) {
        await AddFrontSessionSheet.show(context);
        return;
      }
      final member = (ref.read(allMembersProvider).value ?? const <Member>[]).where((x) => x.id == m).firstOrNull;
      final f = ref.read(frontingNotifierProvider.notifier);
      if (ref.read(quickFrontDefaultBehaviorProvider) == FrontStartBehavior.replace) {
        await f.replaceFronting([m]);
      } else if (!(ref.read(activeSessionsProvider).value ?? const []).any((x) => x.memberId == m && !x.isSleep)) {
        await f.startFronting([m]);
      }
      done = tr(context, '${member?.name ?? '?'} is fronting', '${member?.name ?? '?'} está al frente');
    case 'sleep':
      final active = ref.read(activeSleepSessionProvider).value;
      final sl = ref.read(sleepNotifierProvider.notifier);
      if (active == null) {
        await sl.startSleep();
        done = tr(context, 'Sleep started. Rest well 🌙', 'Empezó el sueño. Descansa 🌙');
      } else {
        await sl.endSleep(active.id);
        done = tr(context, 'Good morning ☀️', 'Buenos días ☀️');
      }
    case 'location':
      final loc = s.target;
      if (loc == null) return;
      final ln = ref.read(locationsNotifierProvider.notifier);
      final name = (ref.read(savedLocationsProvider).value ?? const <SavedLocation>[]).where((l) => l.id == loc).firstOrNull?.name ?? '?';
      if (ref.read(activeLocationSessionProvider)?.locationId == loc) {
        await ln.stopSession();
        done = tr(context, 'Left $name', 'Saliste de $name');
      } else {
        await ln.startSession(loc);
        done = tr(context, 'At $name', 'En $name');
      }
    case 'lost':
      final item = s.target;
      if (item == null) return;
      final it = ref.read(lostItemsProvider).where((i) => i.id == item).firstOrNull;
      if (it == null) return;
      if (it.missing) await n.save(it.record.withFields({'missing': false}));
      final place = (s.place ?? '').trim().isEmpty ? s.name : s.place!.trim();
      await n.create(
        kind: LostKind.spot,
        parentId: item,
        title: place,
        memberId: ref.read(currentFronterProvider).value?.id,
        occurredAt: DateTime.now(),
        isPrivate: true,
      );
      done = tr(context, '${it.name}: $place', '${it.name}: $place');
    case 'mood':
      await showLogMoodSheet(context);
    case 'journal':
      await showJournalEditor(context);
    case 'page':
      final r = s.target;
      if (r != null) GoRouter.of(context).go(r);
  }
  if (done != null && context.mounted) PrismToast.success(context, message: done);
}

// --------------------------------------------------------------------- UI

/// The NFC stickers page (pushed from Settings).
class NfcStickersScreen extends ConsumerWidget {
  const NfcStickersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final stickers = ref.watch(nfcStickersProvider);
    final platform = ref.watch(nfcPlatformProvider);
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'NFC stickers', 'Pegatinas NFC'),
        subtitle: tr(context, 'Tap your phone to log things', 'Acerca el móvil para registrar'),
        showBackButton: Navigator.of(context).canPop(),
      ),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: ClampedBody(
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + NavBarInset.of(context)),
          children: [
            Text(
              tr(
                context,
                'Stick cheap NFC stickers (NTAG213 or similar) around your home. Tap one with your phone and Prism does what you set up — log a switch by the bed, start sleep on the nightstand, note your keys on the hook.',
                'Pega pegatinas NFC baratas (NTAG213 o similares) por casa. Acerca el móvil y Prism hace lo que configures: registrar un cambio junto a la cama, empezar a dormir en la mesilla, anotar las llaves en el gancho.',
              ),
              style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
            ),
            if (!platform.isSupported) ...[
              const SizedBox(height: 10),
              HubPill(tr(context, 'Writing stickers works on Android phones', 'Grabar pegatinas funciona en Android'), icon: PhosphorIcons.info()),
            ],
            const SizedBox(height: 14),
            HubDashedButton(
              label: tr(context, 'New sticker', 'Nueva pegatina'),
              icon: PhosphorIcons.plus(),
              onTap: () => showNfcStickerEditor(context),
            ),
            const SizedBox(height: 10),
            for (final s in stickers)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: HubInset(
                  onTap: () => showNfcStickerEditor(context, sticker: s),
                  child: Row(
                    children: [
                      Text(nfcActions.where((a) => a.$1 == s.action).firstOrNull?.$4 ?? '🏷️', style: const TextStyle(fontSize: 24)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                            Text(
                              [
                                _describe(context, ref, s),
                                if (!s.written) tr(context, 'not written yet', 'sin grabar'),
                                if (s.taps > 0) tr(context, 'tapped ${s.taps}×', 'usada ${s.taps}×'),
                              ].join(' · '),
                              style: theme.textTheme.bodySmall?.copyWith(color: s.written ? cs.onSurfaceVariant : cs.error),
                            ),
                          ],
                        ),
                      ),
                      Icon(PhosphorIcons.caretRight(), size: 16),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Future<void> openNfcStickers(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => const NfcStickersScreen()));

String _describe(BuildContext context, WidgetRef ref, NfcSticker s) {
  final a = nfcActions.where((x) => x.$1 == s.action).firstOrNull;
  final label = a == null ? s.action : tr(context, a.$2, a.$3);
  final t = s.target;
  if (t == null) return label;
  final name = switch (s.action) {
    'front' => (ref.watch(allMembersProvider).value ?? const <Member>[]).where((m) => m.id == t).firstOrNull?.name,
    'location' => (ref.watch(savedLocationsProvider).value ?? const <SavedLocation>[]).where((l) => l.id == t).firstOrNull?.name,
    'lost' => ref.watch(lostItemsProvider).where((i) => i.id == t).firstOrNull?.name,
    'page' => nfcPages().where((p) => p.$1 == t).map((p) => tr(context, p.$2, p.$3)).firstOrNull,
    _ => null,
  };
  return name == null ? label : '$label: $name';
}

Future<void> showNfcStickerEditor(BuildContext context, {NfcSticker? sticker}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _StickerSheet(scroll: scroll, sticker: sticker),
);

class _StickerSheet extends ConsumerStatefulWidget {
  const _StickerSheet({required this.scroll, this.sticker});
  final ScrollController scroll;
  final NfcSticker? sticker;
  @override
  ConsumerState<_StickerSheet> createState() => _StickerSheetState();
}

class _StickerSheetState extends ConsumerState<_StickerSheet> {
  late final _name = TextEditingController(text: widget.sticker?.name ?? '');
  late final _place = TextEditingController(text: widget.sticker?.place ?? '');
  late String _action = widget.sticker?.action ?? 'front';
  late String? _target = widget.sticker?.target;
  bool _writing = false;

  @override
  void dispose() {
    _name.dispose();
    _place.dispose();
    if (_writing) unawaited(ref.read(nfcPlatformProvider).cancel());
    super.dispose();
  }

  bool get _needsTarget => const ['location', 'lost', 'page'].contains(_action);
  bool get _canSave => _name.text.trim().isNotEmpty && (!_needsTarget || _target != null);

  Future<TrackerRecord?> _store() async {
    if (!_canSave) return null;
    final n = ref.read(trackerNotifierProvider.notifier);
    final fields = {'action': _action, 'target': _target, 'place': _action == 'lost' ? _place.text.trim() : null};
    final s = widget.sticker;
    if (s == null) return n.create(kind: nfcStickerKind, title: _name.text.trim(), fields: fields, isPrivate: true);
    final r = s.record.copyWith(title: _name.text.trim()).withFields(fields);
    await n.save(r);
    return r;
  }

  Future<void> _save() async {
    await _store();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _write() async {
    final platform = ref.read(nfcPlatformProvider);
    final st = await platform.status();
    if (!mounted) return;
    if (!st.supported) {
      PrismToast.error(context, message: tr(context, 'This phone can’t write NFC stickers.', 'Este móvil no puede grabar pegatinas NFC.'));
      return;
    }
    if (!st.enabled) {
      PrismToast.error(context, message: tr(context, 'Turn on NFC first.', 'Activa el NFC primero.'));
      await platform.openSettings();
      return;
    }
    final r = await _store();
    if (r == null || !mounted) return;
    setState(() => _writing = true);
    final out = await platform.write(nfcStickerUri(r.id));
    if (!mounted) return;
    setState(() => _writing = false);
    switch (out) {
      case 'ok':
        await ref.read(trackerNotifierProvider.notifier).save(r.withFields({'written': true}));
        if (!mounted) return;
        PrismToast.success(context, message: tr(context, 'Sticker ready! Tap it any time.', '¡Pegatina lista! Acércala cuando quieras.'));
        Navigator.of(context).pop();
      case 'cancelled':
        break;
      case 'readonly':
        PrismToast.error(context, message: tr(context, 'That sticker is locked and can’t be changed.', 'Esa pegatina está bloqueada.'));
      case 'toosmall':
        PrismToast.error(context, message: tr(context, 'That sticker is too small. Try an NTAG213 or bigger.', 'Esa pegatina es muy pequeña. Prueba una NTAG213 o mayor.'));
      case 'unsupported_tag':
        PrismToast.error(context, message: tr(context, 'That kind of sticker isn’t supported.', 'Ese tipo de pegatina no es compatible.'));
      default:
        PrismToast.error(context, message: tr(context, 'Couldn’t write it. Hold the phone still on the sticker and try again.', 'No se pudo grabar. Mantén el móvil quieto sobre la pegatina e inténtalo otra vez.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final s = widget.sticker;
    return SafeArea(
      child: Column(
        children: [
          HmSheetBar(title: s == null ? tr(context, 'New sticker', 'Nueva pegatina') : s.name, canSave: _canSave && !_writing, onSave: _save),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  controller: widget.scroll,
                  padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 32),
                  children: [
                    PrismTextField(
                      controller: _name,
                      labelText: tr(context, 'Name', 'Nombre'),
                      hintText: tr(context, 'Bedside, front door, key hook…', 'Mesilla, puerta, gancho de llaves…'),
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (_) => setState(() {}),
                    ),
                    HmLabel(tr(context, 'When tapped', 'Al acercar el móvil')),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final (k, en, es, e) in nfcActions)
                          PrismChip(
                            label: '$e ${tr(context, en, es)}',
                            selected: _action == k,
                            onTap: () => setState(() {
                              if (_action != k) _target = null;
                              _action = k;
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ..._targetField(context),
                    const SizedBox(height: 24),
                    if (_writing)
                      HubCard(
                        child: Row(
                          children: [
                            Icon(PhosphorIcons.contactlessPayment(), size: 36, color: cs.primary),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                tr(context, 'Hold the back of your phone against the sticker…', 'Acerca la parte de atrás del móvil a la pegatina…'),
                                style: theme.textTheme.titleSmall,
                              ),
                            ),
                            PrismButton(
                              label: tr(context, 'Cancel', 'Cancelar'),
                              density: PrismControlDensity.compact,
                              onPressed: () => ref.read(nfcPlatformProvider).cancel(),
                            ),
                          ],
                        ),
                      )
                    else
                      PrismButton(
                        label: s?.written ?? false ? tr(context, 'Write to another sticker', 'Grabar en otra pegatina') : tr(context, 'Write to a sticker', 'Grabar en una pegatina'),
                        icon: PhosphorIcons.contactlessPayment(),
                        tone: PrismButtonTone.filled,
                        expanded: true,
                        enabled: _canSave && ref.watch(nfcPlatformProvider).isSupported,
                        onPressed: _write,
                      ),
                    const SizedBox(height: 8),
                    Text(
                      tr(
                        context,
                        'The sticker only holds a code that opens Prism — nothing private is stored on it. You can change what it does here any time without rewriting it.',
                        'La pegatina solo guarda un código que abre Prism; nada privado se guarda en ella. Puedes cambiar lo que hace aquí sin volver a grabarla.',
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                    if (s != null) ...[
                      const SizedBox(height: 20),
                      PrismButton(
                        label: tr(context, 'Delete', 'Eliminar'),
                        icon: PhosphorIcons.trash(),
                        tone: PrismButtonTone.destructive,
                        onPressed: () async {
                          final ok = await PrismDialog.confirm(
                            context: context,
                            title: tr(context, 'Delete ${s.name}?', '¿Eliminar ${s.name}?'),
                            message: tr(context, 'Tapping the sticker won’t do anything after this.', 'Después, la pegatina no hará nada.'),
                            confirmLabel: tr(context, 'Delete', 'Eliminar'),
                            cancelLabel: tr(context, 'Cancel', 'Cancelar'),
                            destructive: true,
                          );
                          if (!ok) return;
                          await ref.read(trackerNotifierProvider.notifier).delete(s.id);
                          if (context.mounted) Navigator.of(context).pop();
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _targetField(BuildContext context) {
    switch (_action) {
      case 'front':
        return [
          MemberDropdown.single(
            value: _target,
            label: tr(context, 'Who', 'Quién'),
            noneLabel: tr(context, 'Ask each time', 'Preguntar cada vez'),
            onChanged: (v) => setState(() => _target = v),
          ),
        ];
      case 'location':
        final locs = ref.watch(savedLocationsProvider).value ?? const <SavedLocation>[];
        if (locs.isEmpty) return [Text(tr(context, 'Add a place in Locations first.', 'Añade un lugar en Lugares primero.'))];
        return [
          PrismSelect<String>(
            labelText: tr(context, 'Place', 'Lugar'),
            value: _target,
            items: [for (final l in locs) PrismSelectItem(value: l.id, label: '${l.emoji ?? '📍'} ${l.name}')],
            onChanged: (v) => setState(() => _target = v),
          ),
        ];
      case 'lost':
        final items = ref.watch(lostItemsProvider);
        if (items.isEmpty) return [Text(tr(context, 'Add something in Lost & found first.', 'Añade algo en Objetos perdidos primero.'))];
        return [
          PrismSelect<String>(
            labelText: tr(context, 'What', 'Qué'),
            value: _target,
            items: [for (final i in items) PrismSelectItem(value: i.id, label: '${i.emoji} ${i.name}')],
            onChanged: (v) => setState(() => _target = v),
          ),
          const SizedBox(height: 10),
          PrismTextField(
            controller: _place,
            labelText: tr(context, 'It’s here', 'Está aquí'),
            hintText: tr(context, 'Hook by the door', 'Gancho junto a la puerta'),
            textCapitalization: TextCapitalization.sentences,
          ),
        ];
      case 'page':
        return [
          PrismSelect<String>(
            labelText: tr(context, 'Page', 'Página'),
            value: _target,
            items: [for (final (r, en, es) in nfcPages()) PrismSelectItem(value: r, label: tr(context, en, es))],
            onChanged: (v) => setState(() => _target = v),
          ),
        ];
    }
    return const [];
  }
}
