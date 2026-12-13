import 'package:prism_plurality/shared/widgets/prism_reveal.dart';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:prism_plurality/domain/models/location.dart';
import 'package:prism_plurality/features/locations/hub/location_meta.dart';
import 'package:prism_plurality/features/locations/hub/location_tracking.dart';
import 'package:prism_plurality/features/locations/hub/location_widgets.dart';
import 'package:prism_plurality/features/locations/providers/location_providers.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/utils/prism_image_picker.dart';
import 'package:prism_plurality/shared/widgets/prism_emoji_picker.dart';

import 'package:prism_plurality/shared/ui_kit.dart';

/// Shows a pause picker and applies it. Returns true when paused.
Future<bool> showPauseTracking(BuildContext context, WidgetRef ref) async {
  final now = DateTime.now();
  final options = <(String, DateTime)>[
    (
      tr(context, 'For 1 hour', 'Durante 1 hora'),
      now.add(const Duration(hours: 1)),
    ),
    (
      tr(context, 'For 4 hours', 'Durante 4 horas'),
      now.add(const Duration(hours: 4)),
    ),
    (
      tr(context, 'Until tomorrow morning', 'Hasta mañana por la mañana'),
      DateTime(now.year, now.month, now.day + 1, 7),
    ),
    (
      tr(context, 'For a week', 'Durante una semana'),
      now.add(const Duration(days: 7)),
    ),
  ];
  final picked = await PrismSheet.show<DateTime>(
    context: context,
    title: tr(
      context,
      'Pause automatic logging',
      'Pausar el registro automático',
    ),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (label, until) in options)
            PrismListRow(
              dense: true,
              leading: Icon(PhosphorIcons.pause()),
              title: Text(label),
              onTap: () => Navigator.of(ctx).pop(until),
            ),
        ],
      ),
    ),
  );
  if (picked == null) return false;
  await ref.read(locationPrefsProvider.notifier).update({
    'pausedUntil': picked.toIso8601String(),
  });
  return true;
}

class LocationSettingsView extends ConsumerStatefulWidget {
  const LocationSettingsView({super.key});
  @override
  ConsumerState<LocationSettingsView> createState() =>
      _LocationSettingsViewState();
}

class _LocationSettingsViewState extends ConsumerState<LocationSettingsView> {
  TrackingPermission? _perm;

  @override
  void initState() {
    super.initState();
    _refreshPerm();
  }

  Future<void> _refreshPerm() async {
    final p = await checkTrackingPermission();
    if (mounted) setState(() => _perm = p);
  }

  LocationPrefsNotifier get _prefs => ref.read(locationPrefsProvider.notifier);
  LocationHubActions get _hub => ref.read(locationHubActionsProvider);

  Future<void> _toggleTracking(bool on) async {
    if (!on) {
      await _prefs.update({'enabled': false});
      await ref.read(locationTrackingEngineProvider).stopAll();
      if (mounted) {
        PrismToast.show(
          context,
          message: tr(
            context,
            'Automatic logging is off. All geofences were removed.',
            'Registro automático desactivado. Se quitaron todos los geocercos.',
          ),
        );
      }
      return;
    }
    final ok = await PrismDialog.confirm(
      context: context,
      title: tr(
        context,
        'Turn on automatic visit logging?',
        '¿Activar el registro automático?',
      ),
      message: tr(
        context,
        'Prism will ask your phone to watch the edges of the saved places you choose. '
            'The phone wakes Prism only when you cross one, so it doesn’t keep GPS running. '
            'Only this device is tracked, visits stay in your encrypted data, and you can pause '
            'or switch this off at any time.\n\n'
            'Your phone will ask for location access. Choose “Allow all the time” so arrivals '
            'are noticed while Prism is closed.',
        'Prism pedirá a tu teléfono que vigile los bordes de los lugares que elijas. '
            'El teléfono despierta a Prism solo al cruzar uno, sin mantener el GPS encendido. '
            'Solo se rastrea este dispositivo, las visitas quedan en tus datos cifrados y puedes '
            'pausarlo o desactivarlo cuando quieras.\n\n'
            'Tu teléfono pedirá acceso a la ubicación. Elige «Permitir siempre» para notar '
            'llegadas con Prism cerrado.',
      ),
      confirmLabel: tr(context, 'Continue', 'Continuar'),
      cancelLabel: tr(context, 'Not now', 'Ahora no'),
    );
    if (!ok) return;
    final perm = await requestTrackingPermission();
    if (!mounted) return;
    setState(() => _perm = perm);
    switch (perm) {
      case TrackingPermission.always:
      case TrackingPermission.foregroundOnly:
        await _prefs.update({'enabled': true});
        await ref
            .read(locationTrackingEngineProvider)
            .syncGeofences(force: true);
        if (!mounted) return;
        final untracked = ref
            .read(placeMetaMapProvider)
            .values
            .where((m) => m.isTracked)
            .isEmpty;
        PrismToast.show(
          context,
          message: perm == TrackingPermission.always
              ? (untracked
                    ? tr(
                        context,
                        'On. Add a map position to a place to start detecting it.',
                        'Activado. Añade una posición a un lugar para empezar a detectarlo.',
                      )
                    : tr(
                        context,
                        'Automatic logging is on.',
                        'Registro automático activado.',
                      ))
              : tr(
                  context,
                  'On, but only while Prism is open. Allow “all the time” in settings for background detection.',
                  'Activado, pero solo con Prism abierto. Permite «siempre» en ajustes para la detección en segundo plano.',
                ),
        );
      case TrackingPermission.servicesOff:
        PrismToast.show(
          context,
          message: tr(
            context,
            'Turn on location services first.',
            'Activa primero los servicios de ubicación.',
          ),
        );
      case TrackingPermission.denied:
        PrismToast.show(
          context,
          message: tr(
            context,
            'Location access wasn’t allowed, so nothing changed.',
            'No se permitió la ubicación; no cambió nada.',
          ),
        );
      case TrackingPermission.unsupported:
        PrismToast.show(
          context,
          message: tr(
            context,
            'Automatic logging needs the Android or iOS app.',
            'El registro automático necesita la app de Android o iOS.',
          ),
        );
    }
  }

  String _permLabel(TrackingPermission? p) => switch (p) {
    TrackingPermission.always => tr(
      context,
      'Allowed all the time',
      'Permitido siempre',
    ),
    TrackingPermission.foregroundOnly => tr(
      context,
      'Only while using Prism',
      'Solo mientras usas Prism',
    ),
    TrackingPermission.denied => tr(context, 'Not allowed', 'No permitido'),
    TrackingPermission.servicesOff => tr(
      context,
      'Location services are off',
      'Servicios de ubicación apagados',
    ),
    TrackingPermission.unsupported => tr(
      context,
      'Not available on this device',
      'No disponible en este dispositivo',
    ),
    null => '…',
  };

  Future<void> _pickHour(String key, int current) async {
    final t = await showPrismTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current % 24, minute: 0),
    );
    if (t != null) await _prefs.update({key: t.hour});
  }

  // ── Import / export ──

  Future<void> _export() async {
    final places =
        ref.read(savedLocationsProvider).value ?? const <SavedLocation>[];
    final sessions =
        ref.read(locationSessionsProvider).value ?? const <LocationSession>[];
    final metas = ref.read(placeMetaMapProvider);
    final visits = ref.read(visitMetaMapProvider);
    final data = {
      'format': 'prism.locations',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'places': [
        for (final pl in places)
          {
            ...pl.toJson(),
            'meta': {...?metas[pl.id]?.record?.fields}..remove('placeId'),
          },
      ],
      'visits': [
        for (final s in sessions)
          {
            ...s.toJson(),
            'meta': ({...?visits[s.id]?.record?.fields}
              ..remove('sessionId')
              // Private notes never leave the device in an export.
              ..remove('private')),
          },
      ],
    };
    final text = const JsonEncoder.withIndent('  ').convert(data);
    try {
      final dir = await getTemporaryDirectory();
      final f = File(p.join(dir.path, 'prism-locations.json'));
      await f.writeAsString(text);
      await SharePlus.instance.share(
        ShareParams(files: [XFile(f.path)], subject: 'Prism locations'),
      );
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) {
        PrismToast.show(
          context,
          message: tr(
            context,
            'Copied to clipboard',
            'Copiado al portapapeles',
          ),
        );
      }
    }
  }

  Future<void> _import() async {
    String? text;
    try {
      final res = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json'],
        withData: true,
      );
      final f = res?.files.single;
      if (f == null) return;
      text = f.bytes != null
          ? utf8.decode(f.bytes!)
          : (f.path != null ? await File(f.path!).readAsString() : null);
    } catch (_) {}
    if (text == null || !mounted) return;
    final count = await importLocationsJson(ref, text);
    if (!mounted) return;
    PrismToast.show(
      context,
      message: count == null
          ? tr(
              context,
              'That file isn’t a Prism locations export.',
              'Ese archivo no es una exportación de lugares de Prism.',
            )
          : tr(
              context,
              'Imported ${count.$1} places and ${count.$2} visits',
              'Importados ${count.$1} lugares y ${count.$2} visitas',
            ),
    );
  }

  Future<void> _clearHistory() async {
    final ok = await PrismDialog.confirm(
      context: context,
      title: tr(
        context,
        'Clear all location history?',
        '¿Borrar todo el historial?',
      ),
      message: tr(
        context,
        'Every visit is deleted on all synced devices. Your saved places stay.',
        'Se borran todas las visitas en todos los dispositivos. Tus lugares se quedan.',
      ),
      confirmLabel: tr(context, 'Clear history', 'Borrar historial'),
      cancelLabel: tr(context, 'Cancel', 'Cancelar'),
      destructive: true,
    );
    if (!ok) return;
    final n = await _hub.clearHistory();
    await ref.read(pendingVisitsProvider.notifier).clear();
    if (mounted) {
      PrismToast.show(
        context,
        message: tr(context, 'Deleted $n visits', 'Se borraron $n visitas'),
      );
    }
  }

  Future<void> _addCategory() async {
    final name = TextEditingController();
    String emoji = '📁';
    final ok = await PrismSheet.show<bool>(
      context: context,
      title: tr(context, 'New category', 'Nueva categoría'),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  PrismButton(
                    label: emoji,
                    onPressed: () async {
                      final e = await PrismEmojiPicker.showPicker(ctx);
                      if (e != null) set(() => emoji = e);
                    },
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: PrismTextField(
                      controller: name,
                      labelText: tr(ctx, 'Name', 'Nombre'),
                      autofocus: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              PrismButton(
                label: tr(ctx, 'Add', 'Añadir'),
                tone: PrismButtonTone.filled,
                onPressed: () => Navigator.of(ctx).pop(true),
              ),
            ],
          ),
        ),
      ),
    );
    final n = name.text.trim();
    name.dispose();
    if (ok == true && n.isNotEmpty) await _hub.addCategory(n, emoji);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tp = ref.watch(locationPrefsProvider);
    final settings = ref.watch(locationSettingsProvider);
    final now = DateTime.now();
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final loc = MaterialLocalizations.of(context);
    String hour(int h) =>
        loc.formatTimeOfDay(TimeOfDay(hour: h % 24, minute: 0));
    const dayNames = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    Widget card(List<Widget> children) => PrismSurface(
      padding: EdgeInsets.zero,
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(children: children),
    );

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + NavBarInset.of(context)),
      children: [
        LocSectionHeader(
          tr(
            context,
            'Automatic visit logging',
            'Registro automático de visitas',
          ),
        ),
        card([
          PrismSwitchRow(
            title: tr(
              context,
              'Log visits automatically',
              'Registrar visitas automáticamente',
            ),
            subtitle: tr(
              context,
              'Off by default. Uses your phone’s geofencing, not constant GPS.',
              'Desactivado por defecto. Usa geocercas del teléfono, no GPS constante.',
            ),
            icon: PhosphorIcons.broadcast(),
            value: tp.enabled,
            enabled: locationTrackingSupported,
            onChanged: _toggleTracking,
          ),
          PrismListRow(
            dense: true,
            leading: Icon(PhosphorIcons.shieldCheck()),
            title: Text(
              tr(context, 'Location permission', 'Permiso de ubicación'),
            ),
            subtitle: Text(_permLabel(_perm)),
            trailing: locationTrackingSupported
                ? PrismButton(
                    label: tr(context, 'Settings', 'Ajustes'),
                    density: PrismControlDensity.compact,
                    onPressed: () async {
                      await openLocationAppSettings();
                      await _refreshPerm();
                    },
                  )
                : null,
          ),
          if (!locationTrackingSupported)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Text(
                tr(
                  context,
                  'Browsers and desktops can’t watch places in the background. You can still log visits by hand here and they sync to your phone.',
                  'Los navegadores y ordenadores no pueden vigilar lugares en segundo plano. Puedes registrar visitas a mano y se sincronizan con tu teléfono.',
                ),
                style: muted,
              ),
            ),
        ]),
        PrismReveal(open: tp.enabled, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          card([
            if (tp.pausedAt(now))
              PrismListRow(
                leading: Icon(PhosphorIcons.pause()),
                title: Text(tr(context, 'Paused', 'En pausa')),
                subtitle: Text(
                  tr(
                    context,
                    'Until ${loc.formatShortDate(tp.pausedUntil!)} ${loc.formatTimeOfDay(TimeOfDay.fromDateTime(tp.pausedUntil!))}',
                    'Hasta ${loc.formatShortDate(tp.pausedUntil!)} ${loc.formatTimeOfDay(TimeOfDay.fromDateTime(tp.pausedUntil!))}',
                  ),
                ),
                trailing: PrismButton(
                  label: tr(context, 'Resume', 'Reanudar'),
                  density: PrismControlDensity.compact,
                  onPressed: () => _prefs.update({'pausedUntil': null}),
                ),
              )
            else
              PrismListRow(
                leading: Icon(PhosphorIcons.pause()),
                title: Text(tr(context, 'Pause for a while', 'Pausar un rato')),
                onTap: () => showPauseTracking(context, ref),
                showChevron: true,
              ),
            PrismSwitchRow(
              title: tr(context, 'Log arrivals', 'Registrar llegadas'),
              value: tp.autoArrive,
              onChanged: (v) => _prefs.update({'autoArrive': v}),
            ),
            PrismSwitchRow(
              title: tr(context, 'Log departures', 'Registrar salidas'),
              value: tp.autoDepart,
              onChanged: (v) => _prefs.update({'autoDepart': v}),
            ),
            PrismSwitchRow(
              title: tr(
                context,
                'Ask before saving visits',
                'Preguntar antes de guardar',
              ),
              subtitle: tr(
                context,
                'Detected visits wait for you to confirm them.',
                'Las visitas detectadas esperan tu confirmación.',
              ),
              value: tp.confirm,
              onChanged: (v) => _prefs.update({'confirm': v}),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      tr(
                        context,
                        'Minimum stay: ${tp.minStayMinutes} min',
                        'Estancia mínima: ${tp.minStayMinutes} min',
                      ),
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                ],
              ),
            ),
            Slider(
              value: tp.minStayMinutes.toDouble().clamp(0, 60),
              min: 0,
              max: 60,
              divisions: 12,
              label: '${tp.minStayMinutes} min',
              onChanged: (v) => _prefs.update({'minStay': v.round()}),
            ),
            PrismSwitchRow(
              title: tr(context, 'Battery saver', 'Ahorro de batería'),
              subtitle: tr(
                context,
                'Lets the phone batch geofence checks (arrivals may show a few minutes late).',
                'Deja que el teléfono agrupe comprobaciones (las llegadas pueden tardar unos minutos).',
              ),
              icon: PhosphorIcons.batteryHigh(),
              value: tp.batterySaver,
              onChanged: (v) => _prefs.update({'battery': v}),
            ),
          ]),
          card([
            PrismSwitchRow(
              title: tr(
                context,
                'Only during set hours',
                'Solo en horas fijas',
              ),
              icon: PhosphorIcons.calendarBlank(),
              value: tp.scheduleOn,
              onChanged: (v) => _prefs.update({'scheduleOn': v}),
            ),
            PrismReveal(open: tp.scheduleOn, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              PrismListRow(
                dense: true,
                title: Text(tr(context, 'From', 'Desde')),
                trailing: Text(hour(tp.scheduleStart)),
                onTap: () => _pickHour('scheduleStart', tp.scheduleStart),
              ),
              PrismListRow(
                dense: true,
                title: Text(tr(context, 'Until', 'Hasta')),
                trailing: Text(hour(tp.scheduleEnd)),
                onTap: () => _pickHour('scheduleEnd', tp.scheduleEnd),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: Wrap(
                  spacing: 6,
                  children: [
                    for (var d = 1; d <= 7; d++)
                      PrismChip(
                        label: dayNames[d - 1],
                        selected: tp.scheduleDays.contains(d),
                        onTap: () {
                          final set = {...tp.scheduleDays};
                          set.contains(d) ? set.remove(d) : set.add(d);
                          _prefs.update({
                            'scheduleDays': (set.toList()..sort()),
                          });
                        },
                      ),
                  ],
                ),
              ),
            ])),
          ]),
          card([
            PrismSwitchRow(
              title: tr(context, 'Notify on arrival', 'Avisar al llegar'),
              icon: PhosphorIcons.bellRinging(),
              value: tp.notifyArrive,
              onChanged: (v) => _prefs.update({'notifyArrive': v}),
            ),
            PrismSwitchRow(
              title: tr(context, 'Notify on departure', 'Avisar al salir'),
              value: tp.notifyDepart,
              onChanged: (v) => _prefs.update({'notifyDepart': v}),
            ),
            PrismSwitchRow(
              title: tr(
                context,
                'Hide place names in notifications',
                'Ocultar nombres en notificaciones',
              ),
              subtitle: tr(
                context,
                'Shows “a saved place” instead. Addresses are never shown in notifications.',
                'Muestra «un lugar guardado». Las direcciones nunca aparecen en notificaciones.',
              ),
              value: tp.hideAddressInNotifications,
              onChanged: (v) => _prefs.update({'hideAddress': v}),
            ),
          ]),
        ])),
        LocSectionHeader(tr(context, 'Privacy', 'Privacidad')),
        card([
          PrismSwitchRow(
            title: tr(
              context,
              'Keep exact detection points',
              'Guardar puntos exactos',
            ),
            subtitle: tr(
              context,
              'Stores the coordinates where a visit was detected. Off: only the place is saved.',
              'Guarda las coordenadas donde se detectó una visita. Desactivado: solo el lugar.',
            ),
            value: settings.storePrecise,
            onChanged: (v) => _hub.saveSettings({'precise': v ? true : null}),
          ),
          PrismListRow(
            title: Text(tr(context, 'Keep history for', 'Conservar historial')),
            subtitle: Text(
              settings.retentionDays == 0
                  ? tr(context, 'Forever', 'Siempre')
                  : tr(
                      context,
                      '${settings.retentionDays} days',
                      '${settings.retentionDays} días',
                    ),
            ),
            showChevron: true,
            onTap: () async {
              final v = await PrismSheet.show<int>(
                context: context,
                title: tr(context, 'Keep history for', 'Conservar historial'),
                builder: (ctx) => Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final d in const [0, 30, 90, 180, 365])
                        PrismListRow(
                          dense: true,
                          title: Text(
                            d == 0
                                ? tr(ctx, 'Forever', 'Siempre')
                                : tr(ctx, '$d days', '$d días'),
                          ),
                          selected: settings.retentionDays == d,
                          onTap: () => Navigator.of(ctx).pop(d),
                        ),
                    ],
                  ),
                ),
              );
              if (v == null) return;
              await _hub.saveSettings({'retention': v == 0 ? null : v});
              final n = await _hub.applyRetention(globalDays: v);
              if (n > 0 && context.mounted) {
                PrismToast.show(
                  context,
                  message: tr(
                    context,
                    'Removed $n older visits',
                    'Se quitaron $n visitas antiguas',
                  ),
                );
              }
            },
          ),
          PrismListRow(
            leading: Icon(PhosphorIcons.prohibit()),
            title: Text(
              tr(context, 'Stop tracking now', 'Dejar de rastrear ya'),
            ),
            subtitle: Text(
              tr(
                context,
                'Turns automatic logging off and removes every geofence.',
                'Desactiva el registro y quita todos los geocercos.',
              ),
            ),
            onTap: () => _toggleTracking(false),
          ),
          PrismListRow(
            leading: Icon(PhosphorIcons.trash()),
            title: Text(
              tr(
                context,
                'Clear all location history',
                'Borrar todo el historial',
              ),
            ),
            destructive: true,
            onTap: _clearHistory,
          ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Text(
            tr(
              context,
              'Location history is private: it lives in Prism’s encrypted database, is never shared, and Prism never decides who is fronting or how anyone feels from where you are.',
              'El historial es privado: vive en la base de datos cifrada de Prism, nunca se comparte, y Prism nunca decide quién está al frente ni cómo se siente nadie por dónde estás.',
            ),
            style: muted,
          ),
        ),
        LocSectionHeader(
          tr(context, 'Categories', 'Categorías'),
          action: tr(context, 'Add', 'Añadir'),
          onAction: _addCategory,
        ),
        card([
          for (final c in settings.allCategories)
            PrismListRow(
              dense: true,
              leading: Text(c.emoji, style: const TextStyle(fontSize: 20)),
              title: Text(c.label(context)),
              subtitle: settings.categoryBanners.containsKey(c.id)
                  ? Text(tr(context, 'Has a banner', 'Tiene banner'))
                  : null,
              trailing: PrismPopupMenu<String>(
                items: [
                  PrismMenuItem(
                    value: 'up',
                    icon: PhosphorIcons.arrowUp(),
                    label: tr(context, 'Move up', 'Subir'),
                  ),
                  PrismMenuItem(
                    value: 'down',
                    icon: PhosphorIcons.arrowDown(),
                    label: tr(context, 'Move down', 'Bajar'),
                  ),
                  PrismMenuItem(
                    value: 'banner',
                    icon: PhosphorIcons.image(),
                    label: tr(context, 'Set banner', 'Poner banner'),
                  ),
                  if (settings.categoryBanners.containsKey(c.id))
                    PrismMenuItem(
                      value: 'nobanner',
                      icon: PhosphorIcons.imageBroken(),
                      label: tr(context, 'Remove banner', 'Quitar banner'),
                    ),
                  if (c.isCustom)
                    PrismMenuItem(
                      value: 'delete',
                      icon: PhosphorIcons.trash(),
                      label: tr(context, 'Delete', 'Eliminar'),
                      destructive: true,
                    ),
                ],
                onSelected: (v) async {
                  switch (v) {
                    case 'up':
                      await _hub.moveCategory(c.id, -1);
                    case 'down':
                      await _hub.moveCategory(c.id, 1);
                    case 'banner':
                      final id = await PrismMedia.pickImage(
                        ref,
                        spec: PrismCropSpec.banner,
                      );
                      if (id != null) await _hub.setCategoryBanner(c.id, id);
                    case 'nobanner':
                      await _hub.setCategoryBanner(c.id, null);
                    case 'delete':
                      await _hub.removeCategory(c.id);
                  }
                },
              ),
            ),
        ]),
        LocSectionHeader(tr(context, 'Your data', 'Tus datos')),
        card([
          PrismListRow(
            leading: Icon(PhosphorIcons.export()),
            title: Text(
              tr(
                context,
                'Export places and visits',
                'Exportar lugares y visitas',
              ),
            ),
            subtitle: Text(
              tr(
                context,
                'A JSON file. Private notes are left out.',
                'Un archivo JSON. Sin notas privadas.',
              ),
            ),
            onTap: _export,
          ),
          PrismListRow(
            leading: Icon(PhosphorIcons.downloadSimple()),
            title: Text(
              tr(context, 'Import from a file', 'Importar desde un archivo'),
            ),
            subtitle: Text(
              tr(
                context,
                'Skips places and visits you already have.',
                'Omite lugares y visitas que ya tienes.',
              ),
            ),
            onTap: _import,
          ),
        ]),
      ],
    );
  }
}

/// Imports a `prism.locations` export. Returns (places, visits) added, or
/// null when the text isn't one.
Future<(int, int)?> importLocationsJson(WidgetRef ref, String text) async {
  Map<String, dynamic> j;
  try {
    final v = jsonDecode(text);
    if (v is! Map<String, dynamic> || v['format'] != 'prism.locations') {
      return null;
    }
    j = v;
  } on FormatException {
    return null;
  }
  final n = ref.read(locationsNotifierProvider.notifier);
  final hub = ref.read(locationHubActionsProvider);
  final existing = [...?ref.read(savedLocationsProvider).value];
  final idMap = <String, String>{};
  var places = 0;
  for (final raw in (j['places'] is List ? j['places'] as List : const [])) {
    if (raw is! Map<String, dynamic>) continue;
    final name = raw['name'];
    final oldId = raw['id'];
    if (name is! String || oldId is! String) continue;
    final same = existing.where((e) => e.name == name).firstOrNull;
    if (same != null) {
      idMap[oldId] = same.id;
      continue;
    }
    final created = await n.createLocation(
      name: name,
      emoji: raw['emoji'] as String?,
      colorHex: raw['colorHex'] as String?,
      address: raw['address'] as String?,
      notes: raw['notes'] as String?,
      isFavorite: raw['isFavorite'] == true,
    );
    if (created == null) continue;
    existing.add(created);
    idMap[oldId] = created.id;
    places++;
    final meta = raw['meta'];
    if (meta is Map<String, dynamic> && meta.isNotEmpty) {
      await hub.savePlace(created.id, {...meta}..remove('placeId'));
    }
  }
  final have = {
    for (final s
        in ref.read(locationSessionsProvider).value ??
            const <LocationSession>[])
      '${s.locationId}|${s.startedAt.toIso8601String()}',
  };
  var visits = 0;
  for (final raw in (j['visits'] is List ? j['visits'] as List : const [])) {
    if (raw is! Map<String, dynamic>) continue;
    final place = idMap[raw['locationId']];
    final start = DateTime.tryParse('${raw['startedAt']}');
    final end = DateTime.tryParse('${raw['endedAt']}');
    if (place == null || start == null || end == null) continue;
    if (!have.add('$place|${start.toIso8601String()}')) continue;
    await n.addPastSession(
      locationId: place,
      startedAt: start,
      endedAt: end,
      note: raw['note'] as String?,
    );
    visits++;
  }
  return (places, visits);
}
