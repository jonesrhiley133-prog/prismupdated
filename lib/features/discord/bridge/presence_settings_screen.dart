import 'dart:io';

import 'package:flutter/foundation.dart' show ValueListenable, kIsWeb;
import 'package:flutter/services.dart' show LengthLimitingTextInputFormatter;
import 'package:url_launcher/url_launcher.dart';

import 'package:prism_plurality/features/discord/bridge/discord_auth_manager.dart';
import 'package:prism_plurality/features/discord/bridge/presence_core.dart';
import 'package:prism_plurality/features/discord/bridge/presence_sync_manager.dart';
import 'package:prism_plurality/features/discord/bridge/prism_discord_bridge.dart';
import 'package:prism_plurality/features/discord/discord_presence.dart';
import 'package:prism_plurality/features/headmates/headmate_tools.dart' show HmLabel;
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/member_dropdown.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

Future<void> openDiscordPresence(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const DiscordPresenceScreen()));

String presenceNote(BuildContext context, String? code) => switch (code) {
  'not_needed_desktop' => tr(context, 'Not needed: uses the Discord app on this computer', 'No hace falta: usa la app de Discord de este ordenador'),
  'while_open' => tr(context, 'While Prism is open', 'Mientras Prism esté abierto'),
  'foreground_only' => tr(context, 'While Prism is open or recently used; Android may stop it in the background', 'Con Prism abierto o usado hace poco; Android puede pararlo en segundo plano'),
  'discord_app_required' => tr(context, 'Needs the Discord app installed and signed in on this phone, or a linked account', 'Necesita la app de Discord instalada e iniciada en este móvil, o una cuenta vinculada'),
  'sdk_missing' => tr(context, 'Not in this build: it was built without Discord\'s Social SDK', 'No está en esta versión: se compiló sin el Social SDK de Discord'),
  'ios_not_built' => tr(context, 'Not available on iPhone yet', 'Aún no disponible en iPhone'),
  'needs_builtin_id' => tr(context, 'Linking needs the Discord application built into this version of Prism', 'Vincular necesita la aplicación de Discord incluida en esta versión de Prism'),
  'sdk_url_images' => tr(context, 'Pictures from PluralKit links', 'Fotos de enlaces de PluralKit'),
  'platform' => tr(context, 'Not possible on this device', 'No es posible en este dispositivo'),
  null => '',
  _ => code,
};

String _syncError(BuildContext context, String? e) => switch (e) {
  'not_running' => tr(context, 'Discord isn\'t open (or isn\'t signed in) on this device', 'Discord no está abierto (o sin sesión) en este dispositivo'),
  'rejected' => tr(context, 'Discord turned the Application ID down', 'Discord rechazó el Application ID'),
  'auth' => tr(context, 'Your Discord link expired. Connect Discord again.', 'Tu vínculo con Discord caducó. Vuelve a conectar Discord.'),
  'sdk_missing' => tr(context, 'This build doesn\'t include Discord\'s Social SDK', 'Esta versión no incluye el Social SDK de Discord'),
  'no_app_id' => tr(context, 'Add your Application ID', 'Añade tu Application ID'),
  'network' => tr(context, 'No connection to Discord', 'Sin conexión con Discord'),
  'needs_builtin_id' => tr(context, 'Linking only works with Prism\'s built-in Discord application. Clear your own Application ID to use it.', 'Vincular solo funciona con la aplicación de Discord de Prism. Borra tu propio Application ID para usarla.'),
  'denied' => tr(context, 'Discord didn\'t allow the link', 'Discord no permitió el vínculo'),
  'timeout' => tr(context, 'Discord didn\'t answer', 'Discord no respondió'),
  'sdk_disabled' => tr(context, 'The Social SDK isn\'t turned on for this Discord application', 'El Social SDK no está activado para esta aplicación de Discord'),
  _ => tr(context, 'Couldn\'t update Discord', 'No se pudo actualizar Discord'),
};

class DiscordPresenceScreen extends ConsumerWidget {
  const DiscordPresenceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => PrismPageScaffold(
    topBar: PrismTopBar(
      title: tr(context, 'Presence', 'Presencia'),
      subtitle: tr(context, 'Who\'s fronting, on your Discord profile', 'Quién está al frente, en tu perfil de Discord'),
      showBackButton: Navigator.of(context).canPop(),
    ),
    topBarMaxWidth: PrismTokens.contentMaxWidth,
    bodyPadding: EdgeInsets.zero,
    body: ClampedBody(
      child: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + NavBarInset.of(context)),
        children: const [DiscordPresencePanel()],
      ),
    ),
  );
}

/// The whole presence setup, usable on its own (previews and tests).
class DiscordPresencePanel extends ConsumerStatefulWidget {
  const DiscordPresencePanel({super.key, this.capabilities});

  /// Overrides the platform's capabilities (previews and tests).
  final PresenceCapabilities? capabilities;

  @override
  ConsumerState<DiscordPresencePanel> createState() => _DiscordPresencePanelState();
}

class _DiscordPresencePanelState extends ConsumerState<DiscordPresencePanel> {
  final _appId = TextEditingController();
  final _text = TextEditingController();
  final _details = TextEditingController();
  final _state = TextEditingController();
  final _label = TextEditingController();
  final _url = TextEditingController();
  bool _filled = false;
  bool _help = false;

  @override
  void dispose() {
    for (final c in [_appId, _text, _details, _state, _label, _url]) {
      c.dispose();
    }
    super.dispose();
  }

  void _set(DiscordPresenceSettings Function(DiscordPresenceSettings s) f) =>
      ref.read(discordPresenceSettingsProvider.notifier).update(f);

  void _fill(DiscordPresenceSettings s) {
    if (_filled) return;
    if (s.appId.isEmpty && s.text.isEmpty && s.customDetails.isEmpty && s.buttonUrl.isEmpty && !s.enabled) return;
    _filled = true;
    _appId.text = s.appId;
    _text.text = s.text;
    _details.text = s.customDetails;
    _state.text = s.customState;
    _label.text = s.buttonLabel;
    _url.text = s.buttonUrl;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant);
    final s = ref.watch(discordPresenceSettingsProvider);
    _fill(s);
    final base = widget.capabilities ?? ref.watch(presenceBaseCapabilitiesProvider).value ?? PresenceCapabilities.none;
    final statusL = widget.capabilities == null ? ref.watch(presenceSyncStatusProvider) : null;
    final (visible, preview) = ref.watch(presencePreviewProvider);
    final auth = ref.watch(discordAuthProvider);
    final hasId = s.effectiveAppId.isNotEmpty;
    final idOk = s.appId.trim().isEmpty || DiscordPresenceSettings.validAppId(s.appId);
    final canPublish = base.publishing.usable;
    final isAndroid = !kIsWeb && Platform.isAndroid;

    Widget sw(String title, bool v, ValueChanged<bool> on, {String? sub, bool enabled = true}) => PrismSwitchRow(
      padding: const EdgeInsets.symmetric(vertical: 7),
      title: title,
      subtitle: sub,
      value: v,
      enabled: enabled,
      onChanged: on,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Status ──
        HubCard(
          title: tr(context, 'Discord presence', 'Presencia en Discord'),
          icon: PhosphorIcons.discordLogo(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!canPublish) ...[
                Text(
                  tr(
                    context,
                    'Discord doesn\'t let Prism show presence from this device. Your settings below are kept, and "Fronting status in a channel" (webhooks) works here instead.',
                    'Discord no permite que Prism muestre presencia desde este dispositivo. Tus ajustes se guardan, y «Estado del frente en un canal» (webhooks) sí funciona aquí.',
                  ),
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 8),
                HubPill(presenceNote(context, base.publishing.note), icon: PhosphorIcons.info()),
                const SizedBox(height: 8),
              ] else
                _SyncRow(status: statusL, enabled: s.enabled && hasId, paused: visible.pause),
              sw(
                tr(context, 'Share fronting on Discord', 'Compartir el frente en Discord'),
                s.enabled,
                (v) => _set((x) => x.copyWith(enabled: v, paused: false)),
                sub: hasId ? tr(context, 'Off until you turn it on', 'Desactivado hasta que lo actives') : tr(context, 'Add your Application ID below first', 'Primero añade tu Application ID abajo'),
                enabled: hasId,
              ),
              if (s.enabled)
                sw(
                  tr(context, 'Pause sharing', 'Pausar'),
                  s.paused,
                  (v) => _set((x) => x.copyWith(paused: v)),
                  sub: tr(context, 'Clears your Discord status until you resume', 'Quita tu estado de Discord hasta que lo reanudes'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // ── Discord application ──
        HubCard(
          title: tr(context, 'Discord application', 'Aplicación de Discord'),
          icon: PhosphorIcons.key(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PrismTextField(
                controller: _appId,
                labelText: 'Application ID',
                hintText: discordBuiltInAppId.isNotEmpty ? tr(context, 'Optional: Prism\'s own is built in', 'Opcional: Prism trae uno') : '123456789012345678',
                keyboardType: TextInputType.number,
                errorText: idOk ? null : tr(context, 'That doesn\'t look like an Application ID (15–22 digits)', 'No parece un Application ID (15–22 dígitos)'),
                onChanged: (v) {
                  _filled = true;
                  _set((x) => x.copyWith(appId: v.trim()));
                },
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: HubPill(
                  _help ? tr(context, 'Hide how-to', 'Ocultar') : tr(context, 'How do I get one?', '¿Cómo lo consigo?'),
                  icon: PhosphorIcons.question(),
                  onTap: () => setState(() => _help = !_help),
                ),
              ),
              if (_help) ...[
                const SizedBox(height: 8),
                HubInset(
                  child: Text(
                    tr(
                      context,
                      '1. discord.com/developers/applications › New Application. Its name is what your profile says you\'re "Playing".\n'
                          '2. Copy the Application ID (General Information) here.\n'
                          '3. For phones: Social SDK › enable it for the app. To link your account, also add the redirect discord-<your ID>:/authorize/callback under OAuth2 and turn on Public Client.\n'
                          'Free, no bot, no password. The ID isn\'t secret.',
                      '1. discord.com/developers/applications › New Application. Su nombre es lo que tu perfil dirá que estás «Jugando».\n'
                          '2. Copia aquí el Application ID (General Information).\n'
                          '3. Para móviles: Social SDK › actívalo. Para vincular tu cuenta, añade también la redirección discord-<tu ID>:/authorize/callback en OAuth2 y activa Public Client.\n'
                          'Gratis, sin bot ni contraseña. El ID no es secreto.',
                    ),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: PrismButton(
                    label: tr(context, 'Open the Developer Portal', 'Abrir el Developer Portal'),
                    icon: PhosphorIcons.arrowSquareOut(),
                    density: PrismControlDensity.compact,
                    onPressed: () => launchUrl(Uri.parse('https://discord.com/developers/applications'), mode: LaunchMode.externalApplication),
                  ),
                ),
              ],
              if (isAndroid && base.authentication.usable) ...[
                const SizedBox(height: 14),
                const HmLabel('Discord account'),
                const SizedBox(height: 4),
                Text(
                  auth.linked
                      ? tr(context, 'Linked. Presence goes straight to Discord, even when the Discord app isn\'t open.', 'Vinculada. La presencia va directa a Discord, aunque la app de Discord no esté abierta.')
                      : tr(
                          context,
                          'Optional on Android: without linking, presence goes through the Discord app on this phone. Linking uses Discord\'s own sign-in and asks only to show your activity (openid, sdk.social_layer_presence). Prism never sees your password.',
                          'Opcional en Android: sin vincular, la presencia va por la app de Discord de este móvil. Vincular usa el inicio de sesión de Discord y solo pide mostrar tu actividad (openid, sdk.social_layer_presence). Prism nunca ve tu contraseña.',
                        ),
                  style: muted,
                ),
                if (auth.error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(_syncError(context, auth.error == 'revoked' ? 'auth' : auth.error), style: theme.textTheme.bodySmall?.copyWith(color: cs.error)),
                  ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: auth.linked
                      ? PrismButton(
                          label: tr(context, 'Disconnect Discord', 'Desconectar Discord'),
                          icon: PhosphorIcons.linkBreak(),
                          tone: PrismButtonTone.destructive,
                          onPressed: () => ref.read(discordAuthProvider.notifier).disconnect(s.effectiveAppId),
                        )
                      : PrismButton(
                          label: auth.phase == DiscordAuthPhase.expired ? tr(context, 'Reconnect Discord', 'Reconectar Discord') : tr(context, 'Connect Discord', 'Conectar Discord'),
                          icon: PhosphorIcons.link(),
                          tone: PrismButtonTone.filled,
                          enabled: hasId,
                          isLoading: auth.phase == DiscordAuthPhase.signingIn,
                          onPressed: () => ref.read(discordAuthProvider.notifier).connect(s.effectiveAppId),
                        ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // ── Template ──
        HubCard(
          title: tr(context, 'What it says', 'Qué dice'),
          icon: PhosphorIcons.textAa(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (id, en, es) in [
                    ('fronting', 'Fronting: names', 'Al frente: nombres'),
                    ('system', 'System + fronter', 'Sistema + quién'),
                    ('count', 'How many', 'Cuántos'),
                    ('custom', 'My own words', 'Mis palabras'),
                  ])
                    PrismChip(label: tr(context, en, es), selected: s.template == id, onTap: () => _set((x) => x.copyWith(template: id))),
                ],
              ),
              const SizedBox(height: 12),
              if (s.template == 'custom') ...[
                PrismTextField(
                  controller: _details,
                  labelText: tr(context, 'First line', 'Primera línea'),
                  hintText: 'Currently fronting: {fronter}',
                  onChanged: (v) {
                    _filled = true;
                    _set((x) => x.copyWith(customDetails: v));
                  },
                ),
                const SizedBox(height: 8),
                PrismTextField(
                  controller: _state,
                  labelText: tr(context, 'Second line', 'Segunda línea'),
                  hintText: '{system}',
                  onChanged: (v) {
                    _filled = true;
                    _set((x) => x.copyWith(customState: v));
                  },
                ),
                const SizedBox(height: 4),
                Text(
                  tr(context, 'Fill-ins: {system} {fronter} {cofronters} {count} {all}', 'Comodines: {system} {fronter} {cofronters} {count} {all}'),
                  style: muted,
                ),
              ] else
                PrismTextField(
                  controller: _text,
                  labelText: tr(context, 'Activity description (optional)', 'Descripción (opcional)'),
                  hintText: tr(context, 'e.g. Activity: Fronting', 'p. ej. Actividad: al frente'),
                  inputFormatters: [LengthLimitingTextInputFormatter(128)],
                  onChanged: (v) {
                    _filled = true;
                    _set((x) => x.copyWith(text: v));
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // ── Privacy ──
        HubCard(
          title: tr(context, 'Privacy', 'Privacidad'),
          icon: PhosphorIcons.eyeSlash(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MemberDropdown.multi(
                label: tr(context, 'Never share', 'Nunca compartir'),
                noneLabel: tr(context, 'Everyone may be shown', 'Se puede mostrar a todos'),
                selected: s.hidden,
                onChanged: (v) => _set((x) => x.copyWith(hidden: v)),
              ),
              const SizedBox(height: 4),
              Text(tr(context, 'They\'re left out, or shown as "Someone".', 'Se omiten, o se muestran como «Alguien».'), style: muted),
              sw(tr(context, 'Show system name', 'Mostrar el nombre del sistema'), s.showSystemName, (v) => _set((x) => x.copyWith(showSystemName: v))),
              sw(tr(context, 'Show co-fronters', 'Mostrar co-frentes'), s.showCoFronters, (v) => _set((x) => x.copyWith(showCoFronters: v)),
                  sub: tr(context, 'Off: only the primary fronter', 'Desactivado: solo quien está al frente principal')),
              sw(tr(context, 'Show fronting duration', 'Mostrar la duración'), s.timer, (v) => _set((x) => x.copyWith(timer: v))),
              sw(tr(context, 'Include emoji', 'Incluir emoji'), s.emoji, (v) => _set((x) => x.copyWith(emoji: v))),
              sw(tr(context, 'Show their picture', 'Mostrar su foto'), s.avatar, (v) => _set((x) => x.copyWith(avatar: v)),
                  sub: tr(context, 'PluralKit pictures only (Discord needs a web link)', 'Solo fotos de PluralKit (Discord necesita un enlace web)')),
              sw(tr(context, 'Say "Nobody logged" when nobody is', 'Decir «Nadie registrado» cuando no hay nadie'), s.showNobody, (v) => _set((x) => x.copyWith(showNobody: v)),
                  sub: tr(context, 'Otherwise the status is cleared', 'Si no, se quita el estado')),
              sw(tr(context, 'Pause while Prism is locked', 'Pausar mientras Prism esté bloqueado'), s.pauseWhenLocked, (v) => _set((x) => x.copyWith(pauseWhenLocked: v)),
                  sub: tr(context, 'With a PIN or biometric lock on', 'Con bloqueo por PIN o biometría')),
              const SizedBox(height: 10),
              const HmLabel('Button (optional)'),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: PrismTextField(
                      controller: _label,
                      labelText: tr(context, 'Label', 'Texto'),
                      inputFormatters: [LengthLimitingTextInputFormatter(32)],
                      onChanged: (v) {
                        _filled = true;
                        _set((x) => x.copyWith(buttonLabel: v));
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 3,
                    child: PrismTextField(
                      controller: _url,
                      labelText: tr(context, 'Link', 'Enlace'),
                      hintText: 'https://…',
                      keyboardType: TextInputType.url,
                      onChanged: (v) {
                        _filled = true;
                        _set((x) => x.copyWith(buttonUrl: v.trim()));
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              HmLabel(tr(context, 'Privacy preview', 'Vista previa de privacidad')),
              const SizedBox(height: 6),
              PresencePreviewCard(activity: preview, pause: visible.pause),
              const SizedBox(height: 6),
              Text(
                tr(
                  context,
                  'This is everything that leaves your device. Nothing else from Prism is shared with Discord.',
                  'Esto es todo lo que sale de tu dispositivo. Nada más de Prism se comparte con Discord.',
                ),
                style: muted,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _CompatCard(base: base, status: statusL),
      ],
    );
  }
}

class _SyncRow extends StatelessWidget {
  const _SyncRow({required this.status, required this.enabled, required this.paused});
  final ValueListenable<PresenceSyncStatus>? status;
  final bool enabled;
  final PresencePause paused;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    Widget row(Color c, String text, {VoidCallback? retry}) => Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
          if (retry != null) PrismButton(label: tr(context, 'Retry', 'Reintentar'), density: PrismControlDensity.compact, onPressed: retry),
        ],
      ),
    );
    if (!enabled || paused == PresencePause.disabled) return row(cs.outline, tr(context, 'Off', 'Desactivado'));
    if (paused == PresencePause.manual) return row(Colors.amber, tr(context, 'Paused', 'En pausa'));
    if (paused == PresencePause.locked) return row(Colors.amber, tr(context, 'Paused while Prism is locked', 'En pausa mientras Prism esté bloqueado'));
    final l = status;
    if (l == null) return row(cs.outline, tr(context, 'Starting…', 'Iniciando…'));
    return ValueListenableBuilder<PresenceSyncStatus>(
      valueListenable: l,
      builder: (context, st, _) => switch (st.phase) {
        SyncPhase.synced => row(Colors.green, tr(context, 'Showing on Discord', 'Se muestra en Discord')),
        SyncPhase.sending => row(Colors.amber, tr(context, 'Updating Discord…', 'Actualizando Discord…')),
        SyncPhase.idle => row(cs.outline, paused == PresencePause.nobody ? tr(context, 'Nobody fronting: status cleared', 'Nadie al frente: estado quitado') : tr(context, 'Waiting for a switch', 'Esperando un cambio')),
        SyncPhase.waiting => row(Colors.orange, '${_syncError(context, st.error)}. ${tr(context, 'Trying again soon.', 'Se reintentará pronto.')}'),
        SyncPhase.blocked => row(cs.error, _syncError(context, st.error)),
      },
    );
  }
}

class _CompatCard extends StatelessWidget {
  const _CompatCard({required this.base, required this.status});
  final PresenceCapabilities base;
  final ValueListenable<PresenceSyncStatus>? status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    Widget body(PresenceCapabilities c) {
      Widget line(String name, Capability cap) {
        final (icon, color, word) = switch (cap.state) {
          CapabilityState.verified => (PhosphorIcons.checkCircle(), Colors.green, tr(context, 'Working on this device', 'Funciona en este dispositivo')),
          CapabilityState.untested => (PhosphorIcons.circleDashed(), cs.primary, tr(context, 'Not confirmed yet: confirms itself the first time it works', 'Sin confirmar: se confirma la primera vez que funcione')),
          CapabilityState.limited => (PhosphorIcons.checkCircle(), Colors.amber, tr(context, 'Yes, with a limit', 'Sí, con un límite')),
          CapabilityState.unavailable => (PhosphorIcons.xCircle(), cs.outline, tr(context, 'Not available', 'No disponible')),
        };
        final note = presenceNote(context, cap.note);
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                    Text(note.isEmpty ? word : '$word · $note', style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                  ],
                ),
              ),
            ],
          ),
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            switch (c.route) {
              'desktop_ipc' => tr(context, 'Route: the Discord desktop app on this computer', 'Ruta: la app de escritorio de Discord en este ordenador'),
              'android_sdk' => tr(context, 'Route: Discord\'s Social SDK (Android)', 'Ruta: el Social SDK de Discord (Android)'),
              _ => tr(context, 'No Discord presence route on this device', 'Sin ruta de presencia de Discord en este dispositivo'),
            },
            style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
          line(tr(context, 'Discord sign-in', 'Inicio de sesión de Discord'), c.authentication),
          line(tr(context, 'Showing activity', 'Mostrar actividad'), c.publishing),
          line(tr(context, 'Keeps up in the background', 'Se mantiene en segundo plano'), c.background),
          line(tr(context, 'Pictures', 'Fotos'), c.images),
          line(tr(context, 'Several fronters', 'Varios al frente'), c.multipleFronters),
        ],
      );
    }

    return HubCard(
      title: tr(context, 'Compatibility', 'Compatibilidad'),
      icon: PhosphorIcons.devices(),
      child: status == null
          ? body(base)
          : ValueListenableBuilder<PresenceSyncStatus>(valueListenable: status!, builder: (_, st, _) => body(liveCapabilities(base, st))),
    );
  }
}

/// Roughly how the activity looks on a Discord profile.
class PresencePreviewCard extends StatelessWidget {
  const PresencePreviewCard({super.key, required this.activity, this.pause = PresencePause.none, this.appName = 'Prism'});
  final PresenceActivity? activity;
  final PresencePause pause;
  final String appName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const bg = Color(0xFF232428);
    const dim = Color(0xFFB5BAC1);
    final a = activity;
    if (a == null) {
      final why = switch (pause) {
        PresencePause.disabled => tr(context, 'Nothing is shared: sharing is off', 'No se comparte nada: está desactivado'),
        PresencePause.manual => tr(context, 'Nothing is shared: paused', 'No se comparte nada: en pausa'),
        PresencePause.locked => tr(context, 'Nothing is shared while Prism is locked', 'No se comparte nada mientras Prism esté bloqueado'),
        _ => tr(context, 'Nothing is shared: nobody\'s fronting', 'No se comparte nada: nadie al frente'),
      };
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
        child: Text(why, style: theme.textTheme.bodySmall?.copyWith(color: dim)),
      );
    }
    String elapsed() {
      final d = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(a.startMs!));
      final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
      String two(int n) => n.toString().padLeft(2, '0');
      return '${h > 0 ? '$h:' : ''}${two(m)}:${two(s)} ${tr(context, 'elapsed', 'transcurrido')}';
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr(context, 'PLAYING', 'JUGANDO'), style: theme.textTheme.labelSmall?.copyWith(color: dim, fontWeight: FontWeight.w800, letterSpacing: .6)),
          const SizedBox(height: 8),
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 60,
                  height: 60,
                  child: a.largeImage == null
                      ? ColoredBox(color: const Color(0xFF5865F2), child: Center(child: Icon(PhosphorIcons.sparkle(), size: 30, color: Colors.white)))
                      : Image.network(a.largeImage!, fit: BoxFit.cover, errorBuilder: (_, _, _) => const ColoredBox(color: Color(0xFF5865F2))),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(appName, style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                    Text(a.details, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: Colors.white)),
                    if (a.state != null)
                      Text(
                        a.partySize != null ? '${a.state} (${a.partySize} ${tr(context, 'of', 'de')} ${a.partySize})' : a.state!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(color: Colors.white),
                      ),
                    if (a.startMs != null) Text(elapsed(), style: theme.textTheme.bodySmall?.copyWith(color: dim)),
                  ],
                ),
              ),
            ],
          ),
          if (a.buttonLabel != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 7),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: const Color(0xFF4E5058), borderRadius: BorderRadius.circular(4)),
                child: Text(a.buttonLabel!, style: theme.textTheme.bodySmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w600)),
              ),
            ),
        ],
      ),
    );
  }
}
