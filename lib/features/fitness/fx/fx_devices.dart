// Devices & apps: where Prism's imported data comes from, how syncing is
// going, and what can be done about it. Prism never talks to a watch or
// band directly: it reads Health Connect (Android) or Apple Health (iOS),
// which the device's own app writes to. Every source is labelled that way.
import 'package:go_router/go_router.dart';

import 'package:prism_plurality/features/fitness/fx/fx_data.dart';
import 'package:prism_plurality/features/fitness/fx/fx_widgets.dart';
import 'package:prism_plurality/features/fitness/health/health_integration_screen.dart'
    show healthAvailabilityProvider, platformName;
import 'package:prism_plurality/features/fitness/health/health_sync.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Maker guessed from the app or device name. Null when unknown; never
/// invented.
String? fxManufacturer(String name, List<String> devices) {
  final s = [name, ...devices].join(' ').toLowerCase();
  const makers = [
    ('samsung', 'Samsung'),
    ('galaxy', 'Samsung'),
    ('fitbit', 'Fitbit (Google)'),
    ('pixel', 'Google'),
    ('google', 'Google'),
    ('garmin', 'Garmin'),
    ('zepp', 'Zepp / Amazfit'),
    ('amazfit', 'Zepp / Amazfit'),
    ('xiaomi', 'Xiaomi'),
    ('mi band', 'Xiaomi'),
    ('huawei', 'Huawei'),
    ('oura', 'Oura'),
    ('withings', 'Withings'),
    ('polar', 'Polar'),
    ('suunto', 'Suunto'),
    ('whoop', 'Whoop'),
    ('coros', 'Coros'),
    ('apple', 'Apple'),
    ('iphone', 'Apple'),
    ('watch', null),
    ('strava', 'Strava'),
  ];
  for (final (k, v) in makers) {
    if (s.contains(k) && v != null) return v;
  }
  return null;
}

String fxMetricName(BuildContext c, String key) => switch (key) {
  'workouts' => tr(c, 'Workouts', 'Entrenamientos'),
  'sleepStages' => tr(c, 'Sleep stages', 'Fases del sueño'),
  _ => fxMetric(key)?.label(c) ?? key,
};

String _ago(BuildContext c, DateTime? t) {
  if (t == null) return tr(c, 'never', 'nunca');
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return tr(c, 'just now', 'ahora mismo');
  if (d.inMinutes < 60) return tr(c, '${d.inMinutes} min ago', 'hace ${d.inMinutes} min');
  if (d.inHours < 24) return tr(c, '${d.inHours} h ago', 'hace ${d.inHours} h');
  return fxDate(c, t, time: true);
}

class FxDevicesScreen extends ConsumerStatefulWidget {
  const FxDevicesScreen({super.key});
  @override
  ConsumerState<FxDevicesScreen> createState() => _FxDevicesScreenState();
}

class _FxDevicesScreenState extends ConsumerState<FxDevicesScreen> {
  bool _syncing = false;

  Future<void> _sync() async {
    setState(() => _syncing = true);
    final r = await ref.read(healthSyncProvider).sync(force: true);
    if (!mounted) return;
    setState(() => _syncing = false);
    PrismToast.show(
      context,
      message: r.error != null
          ? tr(context, 'Sync failed: ${r.error}', 'Falló la sincronización: ${r.error}')
          : tr(
              context,
              '${r.workouts} new workouts, ${r.days} days updated, ${r.duplicates} duplicates skipped',
              '${r.workouts} entrenamientos nuevos, ${r.days} días actualizados, ${r.duplicates} duplicados omitidos',
            ),
    );
  }

  Future<void> _save(Map<String, Object?> c) => ref.read(healthSyncProvider).saveSettings(c);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final g = ref.watch(healthGatewayProvider);
    final s = ref.watch(healthSettingsProvider);
    final avail = ref.watch(healthAvailabilityProvider).value;
    final sources = s.sourceInfo;
    final history = s.history;
    final platform = platformName(context, g);
    final status = !g.supported
        ? tr(context, 'Not available on this device', 'No disponible en este dispositivo')
        : avail != null && avail != 'available'
        ? tr(context, '$platform isn\'t ready ($avail)', '$platform no está listo ($avail)')
        : s.connected
        ? (s.denied.isEmpty
              ? tr(context, 'Connected', 'Conectado')
              : tr(context, 'Connected, some data refused', 'Conectado, algunos datos rechazados'))
        : tr(context, 'Not connected', 'No conectado');

    return PrismPageScaffold(
      topBar: PrismTopBar(title: tr(context, 'Devices & apps', 'Dispositivos y apps'), showBackButton: true),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: ClampedBody(
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + NavBarInset.of(context)),
          children: [
            PrismSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        s.connected ? Icons.link : Icons.link_off,
                        color: s.connected ? t.colorScheme.primary : t.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(platform, style: t.textTheme.titleMedium),
                            Text(status, style: t.textTheme.bodySmall),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    tr(
                      context,
                      'Watches, rings and bands write to $platform through their own app. Prism reads $platform; it never connects to a device directly.',
                      'Relojes, anillos y pulseras escriben en $platform mediante su propia app. Prism lee $platform; nunca se conecta directamente a un dispositivo.',
                    ),
                    style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                  ),
                  FxRow(
                    label: tr(context, 'Last successful sync', 'Última sincronización'),
                    value: _ago(context, s.lastSync),
                  ),
                  if (s.lastError != null && s.lastError != 'denied')
                    FxRow(label: tr(context, 'Last error', 'Último error'), value: s.lastError!),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (s.connected)
                        PrismButton(
                          label: _syncing
                              ? tr(context, 'Syncing…', 'Sincronizando…')
                              : tr(context, 'Sync now', 'Sincronizar ahora'),
                          icon: Icons.sync,
                          tone: PrismButtonTone.filled,
                          enabled: !_syncing,
                          onPressed: _sync,
                        ),
                      PrismButton(
                        label: s.connected
                            ? tr(context, 'Permissions & data types', 'Permisos y tipos de datos')
                            : tr(context, 'Connect', 'Conectar'),
                        icon: Icons.verified_user_outlined,
                        onPressed: () => context.push('/fitness/integrations'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            FxSection(
              title: tr(context, 'Sync settings', 'Ajustes de sincronización'),
              icon: Icons.settings_suggest_outlined,
              child: PrismSurface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PrismSwitchRow(
                      title: tr(context, 'Automatic sync', 'Sincronización automática'),
                      subtitle: tr(
                        context,
                        'Off means only "Sync now" imports anything.',
                        'Desactivada, solo "Sincronizar ahora" importa algo.',
                      ),
                      value: s.autoSync,
                      onChanged: (v) => _save({'autoSync': v}),
                    ),
                    PrismSwitchRow(
                      title: tr(context, 'Sync when Prism opens', 'Sincronizar al abrir Prism'),
                      subtitle: tr(
                        context,
                        'About a minute after opening, then every 30 minutes while open.',
                        'Un minuto después de abrir y luego cada 30 minutos mientras esté abierto.',
                      ),
                      value: s.syncOnOpen,
                      enabled: s.autoSync,
                      onChanged: (v) => _save({'syncOnOpen': v}),
                    ),
                    FxRow(
                      label: tr(context, 'History to import', 'Historial a importar'),
                      hint: tr(
                        context,
                        'Change it under Permissions & data types.',
                        'Cámbialo en Permisos y tipos de datos.',
                      ),
                      value: tr(context, '${s.historyDays} days', '${s.historyDays} días'),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        tr(
                          context,
                          'Background sync while Prism is closed isn\'t available in this version. Data recorded meanwhile is kept by $platform and imported next time.',
                          'La sincronización en segundo plano con Prism cerrado no está disponible en esta versión. $platform guarda lo registrado y se importa la próxima vez.',
                        ),
                        style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            FxSection(
              title: tr(context, 'Sources', 'Fuentes'),
              icon: Icons.watch_outlined,
              child: sources.isEmpty
                  ? FxEmpty(
                      tr(
                        context,
                        'Apps and devices appear here after the first sync that finds data.',
                        'Las apps y dispositivos aparecen aquí tras la primera sincronización con datos.',
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final src in _ordered(sources, s.priority))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: PrismSurface(
                              onTap: () => showFxSourceSheet(context, src, platform),
                              child: Row(
                                children: [
                                  Icon(
                                    src.devices.isEmpty ? Icons.apps : Icons.watch,
                                    color: t.colorScheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(src.name, style: t.textTheme.titleSmall),
                                        Text(
                                          [
                                            tr(context, 'via $platform', 'vía $platform'),
                                            if (src.devices.isNotEmpty) src.devices.join(', '),
                                            tr(
                                              context,
                                              'seen ${_ago(context, src.lastSeen)}',
                                              'visto ${_ago(context, src.lastSeen)}',
                                            ),
                                          ].join(' · '),
                                          style: t.textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.chevron_right),
                                ],
                              ),
                            ),
                          ),
                        if (sources.length > 1) _PriorityCard(sources: sources, priority: s.priority),
                      ],
                    ),
            ),
            FxSection(
              title: tr(context, 'Sync history', 'Historial de sincronización'),
              icon: Icons.history,
              child: history.isEmpty
                  ? FxEmpty(tr(context, 'No syncs yet.', 'Aún no hay sincronizaciones.'))
                  : PrismSurface(
                      child: Column(
                        children: [
                          for (final h in history.take(15))
                            FxRow(
                              icon: switch (h.status) {
                                'failed' => Icons.error_outline,
                                'partial' => Icons.warning_amber_outlined,
                                _ => Icons.check_circle_outline,
                              },
                              label: [
                                _ago(context, h.at),
                                switch (h.trigger) {
                                  'auto' => tr(context, 'automatic', 'automática'),
                                  _ => tr(context, 'manual', 'manual'),
                                },
                              ].join(' · '),
                              hint:
                                  h.error ??
                                  [
                                    for (final e in h.categories.entries)
                                      if (e.value != 'ok' && e.value != 'empty') '${e.key}: ${e.value}',
                                  ].join(', ').let((v) => v.isEmpty ? null : v),
                              value: h.status == 'failed'
                                  ? tr(context, 'Failed', 'Falló')
                                  : tr(context, '+${h.created} · ${h.days} d', '+${h.created} · ${h.days} d'),
                            ),
                          if (history.first.status != 'ok' && s.connected)
                            TextButtonLikeFx(
                              icon: Icons.replay,
                              label: tr(context, 'Retry now', 'Reintentar ahora'),
                              onTap: _sync,
                            ),
                        ],
                      ),
                    ),
            ),
            FxSection(
              title: tr(context, 'Troubleshooting', 'Solución de problemas'),
              icon: Icons.help_outline,
              child: PrismSurface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (en, es) in [
                      (
                        'Nothing imports: open your device\'s app (Samsung Health, Fitbit, Garmin Connect…) and turn on sharing with $platform there.',
                        'No se importa nada: abre la app de tu dispositivo (Samsung Health, Fitbit, Garmin Connect…) y activa compartir con $platform.',
                      ),
                      (
                        'Some metrics missing: not every device measures everything. Check Permissions & data types for refused items.',
                        'Faltan métricas: no todos los dispositivos lo miden todo. Revisa en Permisos y tipos de datos lo rechazado.',
                      ),
                      (
                        'Numbers differ from the device app: two apps can report the same day. Set which one wins under Source priority.',
                        'Los números difieren: dos apps pueden informar el mismo día. Elige cuál gana en Prioridad de fuentes.',
                      ),
                      (
                        'Battery level: $platform doesn\'t share device battery with other apps, so Prism can\'t show it.',
                        'Batería: $platform no comparte la batería del dispositivo con otras apps, así que Prism no puede mostrarla.',
                      ),
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Text(tr(context, en, es), style: t.textTheme.bodyMedium),
                      ),
                  ],
                ),
              ),
            ),
            const _AttributionCard(),
          ],
        ),
      ),
    );
  }
}

List<HealthSourceInfo> _ordered(List<HealthSourceInfo> list, List<String> priority) {
  int rank(HealthSourceInfo s) {
    final i = priority.indexOf(s.name);
    return i < 0 ? 999 : i;
  }

  return [...list]..sort((a, b) => rank(a).compareTo(rank(b)));
}

extension _Let<T> on T {
  R let<R>(R Function(T) f) => f(this);
}

class _PriorityCard extends ConsumerWidget {
  const _PriorityCard({required this.sources, required this.priority});
  final List<HealthSourceInfo> sources;
  final List<String> priority;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final order = [for (final s in _ordered(sources, priority)) s.name];
    Future<void> move(int i, int d) async {
      final next = [...order];
      final j = i + d;
      if (j < 0 || j >= next.length) return;
      final x = next.removeAt(i);
      next.insert(j, x);
      await ref.read(healthSyncProvider).saveSettings({'priority': next});
    }

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: PrismSurface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr(context, 'Source priority', 'Prioridad de fuentes'), style: t.textTheme.titleSmall),
            Text(
              tr(
                context,
                'When two sources report the same metric for the same day, the higher one is used. Values from different sources are never added together. Applies from the next sync.',
                'Si dos fuentes informan la misma métrica el mismo día, se usa la de más arriba. Nunca se suman valores de fuentes distintas. Se aplica desde la próxima sincronización.',
              ),
              style: t.textTheme.bodySmall,
            ),
            for (final (i, name) in order.indexed)
              Row(
                children: [
                  SizedBox(width: 24, child: Text('${i + 1}', style: t.textTheme.labelLarge)),
                  Expanded(child: Text(name)),
                  PrismIconButton(
                    icon: Icons.arrow_upward,
                    size: 34,
                    tooltip: tr(context, 'Move up', 'Subir'),
                    enabled: i > 0,
                    onPressed: () => move(i, -1),
                  ),
                  PrismIconButton(
                    icon: Icons.arrow_downward,
                    size: 34,
                    tooltip: tr(context, 'Move down', 'Bajar'),
                    enabled: i < order.length - 1,
                    onPressed: () => move(i, 1),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// One source's details.
Future<void> showFxSourceSheet(
  BuildContext context,
  HealthSourceInfo src,
  String platform,
) => PrismSheet.show<void>(
  context: context,
  title: src.name,
  builder: (ctx) => Consumer(
    builder: (ctx, ref, _) {
      final t = Theme.of(ctx);
      final maker = fxManufacturer(src.name, src.devices);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          FxRow(
            label: tr(ctx, 'Connection', 'Conexión'),
            value: tr(ctx, 'Through $platform', 'A través de $platform'),
          ),
          FxRow(
            label: tr(ctx, 'Manufacturer', 'Fabricante'),
            value: maker ?? tr(ctx, 'Not reported', 'No informado'),
          ),
          FxRow(
            label: tr(ctx, 'Devices reported', 'Dispositivos informados'),
            value: src.devices.isEmpty
                ? tr(ctx, 'None (app data)', 'Ninguno (datos de app)')
                : src.devices.join(', '),
          ),
          FxRow(label: tr(ctx, 'Last data seen', 'Últimos datos'), value: _ago(ctx, src.lastSeen)),
          FxRow(
            label: tr(ctx, 'Readings in last sync', 'Lecturas en la última sincronización'),
            value: '${src.records}',
          ),
          FxRow(
            label: tr(ctx, 'Battery', 'Batería'),
            value: tr(ctx, 'Not shared by $platform', '$platform no la comparte'),
          ),
          if (src.raw != null && src.raw != src.name)
            FxRow(label: tr(ctx, 'App id', 'Id de app'), value: src.raw!),
          const SizedBox(height: 8),
          Text(tr(ctx, 'Metrics from this source', 'Métricas de esta fuente'), style: t.textTheme.titleSmall),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final m in src.metrics)
                PrismChip(label: fxMetricName(ctx, m), selected: false, onTap: null),
            ],
          ),
          const SizedBox(height: 16),
          PrismButton(
            label: tr(
              ctx,
              'Remove workouts imported from ${src.name}',
              'Borrar entrenamientos importados de ${src.name}',
            ),
            icon: Icons.delete_outline,
            tone: PrismButtonTone.destructive,
            onPressed: () async {
              final ok = await PrismDialog.confirm(
                context: ctx,
                title: tr(ctx, 'Remove these workouts?', '¿Borrar estos entrenamientos?'),
                message: tr(
                  ctx,
                  'Workouts imported from ${src.name} are removed from Prism. Ones you edited stay, daily totals stay, and nothing changes in $platform or on the device. Stopping future imports is done in Permissions & data types.',
                  'Se borran de Prism los entrenamientos importados de ${src.name}. Los editados se quedan, los totales diarios también y nada cambia en $platform ni en el dispositivo. Para dejar de importar, usa Permisos y tipos de datos.',
                ),
                confirmLabel: tr(ctx, 'Remove', 'Borrar'),
                destructive: true,
              );
              if (!ok) return;
              final n = await ref.read(healthSyncProvider).removeWorkoutsFrom(src.name);
              if (ctx.mounted) {
                PrismToast.show(ctx, message: tr(ctx, '$n workouts removed', '$n entrenamientos borrados'));
                Navigator.of(ctx).pop();
              }
            },
          ),
        ],
      );
    },
  ),
);

class _AttributionCard extends ConsumerWidget {
  const _AttributionCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fs = ref.watch(fxSettingsProvider);
    return FxSection(
      title: tr(context, 'Who imported data belongs to', 'De quién son los datos importados'),
      icon: Icons.people_outline,
      child: PrismSurface(
        child: PrismSwitchRow(
          title: tr(
            context,
            'Offer to match imports to fronting',
            'Ofrecer asignar importaciones por frente',
          ),
          subtitle: tr(
            context,
            'Imported data is shared-body by default. When on, History can attribute imported workouts to whoever was fronting at the time they were recorded.',
            'Los datos importados son del cuerpo compartido por defecto. Si se activa, el Historial puede asignar entrenamientos importados a quien estaba al frente cuando se registraron.',
          ),
          value: fs.attributeImports,
          onChanged: (v) => fxSaveSettings(ref, {'attributeImports': v}),
        ),
      ),
    );
  }
}
