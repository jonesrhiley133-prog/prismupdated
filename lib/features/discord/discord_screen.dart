import 'package:url_launcher/url_launcher.dart';

import 'package:prism_plurality/features/discord/bridge/presence_core.dart' show PresencePause;
import 'package:prism_plurality/features/discord/bridge/presence_settings_screen.dart';
import 'package:prism_plurality/features/discord/bridge/prism_discord_bridge.dart';
import 'package:prism_plurality/features/discord/discord_presence.dart';
import 'package:prism_plurality/features/discord/discord_servers.dart';
import 'package:prism_plurality/features/discord/discord_webhook_screen.dart';
import 'package:prism_plurality/features/home/hub/home_data.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

const discordBlurple = Color(0xFF5865F2);

Future<void> openDiscordSettings(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const DiscordSettingsScreen()));

Future<void> _open(String url) async {
  final u = Uri.tryParse(url);
  if (u != null) await launchUrl(u, mode: LaunchMode.externalApplication);
}

String _inviteUrl(String code) => 'https://discord.gg/$code';

// ───────────────────────────── Settings page ─────────────────────────────

class DiscordSettingsScreen extends ConsumerWidget {
  const DiscordSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: 'Discord',
        subtitle: tr(context, 'Rich Presence and server widgets', 'Rich Presence y widgets de servidor'),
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
                'Show who\'s fronting on your Discord profile, and keep an eye on your servers from Home.',
                'Muestra quién está al frente en tu perfil de Discord y sigue tus servidores desde Inicio.',
              ),
              style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 14),
            const DiscordWebhooksCard(),
            const SizedBox(height: 14),
            const DiscordPresenceCard(),
            const SizedBox(height: 14),
            const DiscordServersCard(),
          ],
        ),
      ),
    );
  }
}

/// The entry to Settings › Integrations › Discord › Presence.
class DiscordPresenceCard extends ConsumerWidget {
  const DiscordPresenceCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final s = ref.watch(discordPresenceSettingsProvider);
    final caps = ref.watch(presenceBaseCapabilitiesProvider).value;
    final (visible, preview) = ref.watch(presencePreviewProvider);
    final String state;
    if (caps != null && !caps.publishing.usable) {
      state = presenceNote(context, caps.publishing.note);
    } else if (!s.enabled) {
      state = tr(context, 'Off', 'Desactivado');
    } else if (visible.pause == PresencePause.manual || visible.pause == PresencePause.locked) {
      state = tr(context, 'Paused', 'En pausa');
    } else {
      state = tr(context, 'On', 'Activado');
    }
    return HubCard(
      title: tr(context, 'Presence on your profile', 'Presencia en tu perfil'),
      icon: PhosphorIcons.userCircle(),
      onOpen: () => openDiscordPresence(context),
      openLabel: tr(context, 'Set up', 'Configurar'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr(
              context,
              'Rich Presence: "Playing Prism — Fronting: …" under your name. Off until you turn it on. $state.',
              'Rich Presence: «Jugando a Prism — Al frente: …» bajo tu nombre. Desactivado hasta que lo actives. $state.',
            ),
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          if (s.enabled) ...[
            const SizedBox(height: 10),
            PresencePreviewCard(activity: preview, pause: visible.pause),
          ],
        ],
      ),
    );
  }
}

class DiscordServersCard extends ConsumerWidget {
  const DiscordServersCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final servers = ref.watch(discordServersProvider);
    final layout = ref.watch(effectiveHomeLayoutProvider);
    final onHome = !layout.hidden.contains(HomeSection.discord);
    return HubCard(
      title: tr(context, 'Server widgets', 'Widgets de servidor'),
      icon: PhosphorIcons.usersThree(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr(
              context,
              'See who\'s online and who\'s in voice on your servers, right on Home, and join in one tap. The server needs its widget turned on: Server Settings › Widget › Enable Server Widget.',
              'Mira quién está en línea y en voz en tus servidores, en Inicio, y únete con un toque. El servidor necesita el widget activado: Ajustes del servidor › Widget › Habilitar widget del servidor.',
            ),
            style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          for (final s in servers)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: HubInset(
                child: Row(
                  children: [
                    DiscordServerIcon(name: s.name, url: s.iconUrl, size: 34),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                          _OnlineLine(server: s),
                        ],
                      ),
                    ),
                    PrismPopupMenu<String>(
                      items: [
                        PrismMenuItem(value: 'up', label: tr(context, 'Move up', 'Subir'), icon: PhosphorIcons.arrowUp()),
                        PrismMenuItem(value: 'delete', label: tr(context, 'Remove', 'Quitar'), icon: PhosphorIcons.trash(), destructive: true),
                      ],
                      onSelected: (v) async {
                        final n = ref.read(trackerNotifierProvider.notifier);
                        if (v == 'delete') {
                          await n.delete(s.id);
                        } else {
                          final i = servers.indexOf(s);
                          if (i <= 0) return;
                          final list = [...servers]..removeAt(i)..insert(i - 1, s);
                          for (var k = 0; k < list.length; k++) {
                            if (list[k].order != k) await n.save(list[k].record.withFields({'order': k}));
                          }
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
          HubDashedButton(
            label: tr(context, 'Add a server', 'Añadir un servidor'),
            icon: PhosphorIcons.plus(),
            onTap: () => showAddDiscordServer(context),
          ),
          if (servers.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(onHome ? PhosphorIcons.checkCircle() : PhosphorIcons.house(), size: 18, color: onHome ? Colors.green : cs.onSurfaceVariant),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    onHome ? tr(context, 'Showing on Home', 'Se muestra en Inicio') : tr(context, 'Not on Home yet', 'Aún no está en Inicio'),
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                if (!onHome)
                  PrismButton(
                    label: tr(context, 'Add to Home', 'Añadir a Inicio'),
                    tone: PrismButtonTone.filled,
                    density: PrismControlDensity.compact,
                    onPressed: () => _addToHome(ref),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> _addToHome(WidgetRef ref) {
  final layout = ref.read(effectiveHomeLayoutProvider);
  final order = [...layout.order]..remove(HomeSection.discord);
  // Under the fronting card, where it's easy to see.
  final at = order.indexOf(HomeSection.fronting);
  order.insert(at < 0 ? 0 : at + 1, HomeSection.discord);
  return saveHomeLayout(
    ref,
    layout.copyWith(order: order, hidden: {...layout.hidden}..remove(HomeSection.discord)),
    owner: ref.read(homeLayoutOwnerProvider),
  );
}

class _OnlineLine extends ConsumerWidget {
  const _OnlineLine({required this.server});
  final DiscordServer server;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final w = ref.watch(discordWidgetProvider(server.guildId));
    final style = theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant);
    return w.when(
      data: (w) => Text(tr(context, '${w.online} online', '${w.online} en línea'), style: style),
      loading: () => Text('…', style: style),
      error: (e, _) => Text(_errorText(context, e), style: style?.copyWith(color: cs.error)),
    );
  }
}

String _errorText(BuildContext context, Object e) => switch (e is DiscordApiException ? e.code : '') {
  'widget_disabled' => tr(context, 'Widget is off in this server\'s settings', 'El widget está desactivado en este servidor'),
  'not_found' => tr(context, 'Server not found', 'Servidor no encontrado'),
  'rate_limited' => tr(context, 'Discord says slow down; try again soon', 'Discord pide esperar; prueba en un rato'),
  'offline' => tr(context, 'Can\'t reach Discord', 'No se puede conectar con Discord'),
  _ => tr(context, 'Couldn\'t load', 'No se pudo cargar'),
};

class DiscordServerIcon extends StatelessWidget {
  const DiscordServerIcon({super.key, required this.name, this.url, this.size = 40});
  final String name;
  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final letters = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2).map((w) => w.characters.first).join();
    final fallback = ColoredBox(
      color: discordBlurple,
      child: Center(
        child: Text(letters.isEmpty ? '#' : letters,
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: size * .36)),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * .3),
      child: SizedBox(
        width: size,
        height: size,
        child: url == null ? fallback : Image.network(url!, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback),
      ),
    );
  }
}

Future<void> showAddDiscordServer(BuildContext context) => PrismSheet.show<void>(
  context: context,
  title: tr(context, 'Add a Discord server', 'Añadir un servidor de Discord'),
  builder: (ctx) => const _AddServer(),
);

class _AddServer extends ConsumerStatefulWidget {
  const _AddServer();

  @override
  ConsumerState<_AddServer> createState() => _AddServerState();
}

class _AddServerState extends ConsumerState<_AddServer> {
  final _c = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final input = _c.text.trim();
    if (input.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final found = await lookUpDiscordServer(ref.read(discordApiProvider), input);
      await saveDiscordServer(ref, found);
      if (!mounted) return;
      Navigator.of(context).pop();
      if (found.widgetOn) {
        PrismToast.success(context, message: tr(context, 'Added ${found.name}', '${found.name} añadido'));
      } else {
        PrismToast.show(
          context,
          message: tr(
            context,
            'Added. Turn on the widget in Server Settings › Widget to see who\'s online.',
            'Añadido. Activa el widget en Ajustes del servidor › Widget para ver quién está en línea.',
          ),
        );
      }
    } catch (e) {
      setState(() {
        _busy = false;
        _error = _errorText(context, e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr(
              context,
              'Paste an invite link (discord.gg/…) or the server ID (Server Settings › Widget shows it).',
              'Pega una invitación (discord.gg/…) o el ID del servidor (está en Ajustes del servidor › Widget).',
            ),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          PrismTextField(
            controller: _c,
            autofocus: true,
            hintText: 'discord.gg/…',
            errorText: _error,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _add(),
          ),
          const SizedBox(height: 12),
          PrismButton(
            label: tr(context, 'Add', 'Añadir'),
            tone: PrismButtonTone.filled,
            isLoading: _busy,
            expanded: true,
            onPressed: _add,
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────── Home card ─────────────────────────────

class DiscordHomeCard extends ConsumerWidget {
  const DiscordHomeCard({super.key, this.title});
  final String? title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final servers = ref.watch(discordServersProvider);
    return HubCard(
      title: title ?? 'Discord',
      icon: PhosphorIcons.discordLogo(),
      onOpen: () => openDiscordSettings(context),
      openLabel: tr(context, 'Manage', 'Gestionar'),
      child: servers.isEmpty
          ? HubDashedButton(
              label: tr(context, 'Add a Discord server', 'Añadir un servidor de Discord'),
              icon: PhosphorIcons.plus(),
              onTap: () => showAddDiscordServer(context),
            )
          : Column(
              children: [
                for (var i = 0; i < servers.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  DiscordServerTile(server: servers[i]),
                ],
              ],
            ),
    );
  }
}

class DiscordServerTile extends ConsumerWidget {
  const DiscordServerTile({super.key, required this.server, this.widgetOverride});
  final DiscordServer server;

  /// Shown instead of the live widget (previews and tests).
  final DiscordWidget? widgetOverride;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final live = widgetOverride == null ? ref.watch(discordWidgetProvider(server.guildId)) : AsyncData(widgetOverride!);
    final w = live.value;
    final invite = server.invite != null ? _inviteUrl(server.invite!) : w?.invite;
    return HubInset(
      onTap: w == null ? null : () => _showOnline(context, server, w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              DiscordServerIcon(name: w?.name ?? server.name, url: server.iconUrl),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(w?.name ?? server.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    live.when(
                      data: (w) => Row(
                        children: [
                          Container(width: 8, height: 8, decoration: const BoxDecoration(color: Color(0xFF23A55A), shape: BoxShape.circle)),
                          const SizedBox(width: 5),
                          Text(tr(context, '${w.online} online', '${w.online} en línea'),
                              style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                        ],
                      ),
                      loading: () => Text('…', style: theme.textTheme.bodySmall),
                      error: (e, _) => Text(_errorText(context, e), style: theme.textTheme.bodySmall?.copyWith(color: cs.error)),
                    ),
                  ],
                ),
              ),
              if (invite != null)
                PrismButton(
                  label: tr(context, 'Join', 'Unirse'),
                  tone: PrismButtonTone.filled,
                  density: PrismControlDensity.compact,
                  onPressed: () => _open(invite),
                ),
            ],
          ),
          if (w != null && w.members.isNotEmpty) ...[
            const SizedBox(height: 10),
            _AvatarStack(members: w.members, more: w.online - w.members.take(9).length),
          ],
          if (w != null && w.busyVoice.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (name, n) in w.busyVoice.take(4)) HubPill('$name · $n', icon: PhosphorIcons.speakerHigh()),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

Color _statusColor(String s) => switch (s) {
  'idle' => const Color(0xFFF0B232),
  'dnd' => const Color(0xFFF23F43),
  _ => const Color(0xFF23A55A),
};

class _Avatar extends StatelessWidget {
  const _Avatar({required this.member, this.size = 28});
  final DiscordWidgetMember member;
  final double size;

  @override
  Widget build(BuildContext context) {
    final bg = Theme.of(context).colorScheme.surface;
    final fallback = ColoredBox(
      color: discordBlurple,
      child: Center(child: Text(member.name.characters.firstOrNull?.toUpperCase() ?? '?', style: TextStyle(color: Colors.white, fontSize: size * .42))),
    );
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          ClipOval(
            child: SizedBox(
              width: size,
              height: size,
              child: member.avatarUrl == null ? fallback : Image.network(member.avatarUrl!, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback),
            ),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: size * .34,
              height: size * .34,
              decoration: BoxDecoration(color: _statusColor(member.status), shape: BoxShape.circle, border: Border.all(color: bg, width: 1.5)),
            ),
          ),
        ],
      ),
    );
  }
}

class _AvatarStack extends StatelessWidget {
  const _AvatarStack({required this.members, required this.more});
  final List<DiscordWidgetMember> members;
  final int more;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shown = members.take(9).toList();
    return Row(
      children: [
        SizedBox(
          height: 28,
          width: 28 + (shown.length - 1) * 20.0,
          child: Stack(
            children: [
              for (var i = 0; i < shown.length; i++) Positioned(left: i * 20.0, child: _Avatar(member: shown[i])),
            ],
          ),
        ),
        if (more > 0) ...[
          const SizedBox(width: 8),
          Text('+$more', style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
        ],
      ],
    );
  }
}

Future<void> _showOnline(BuildContext context, DiscordServer server, DiscordWidget w) => PrismSheet.show<void>(
  context: context,
  title: w.name,
  subtitle: tr(context, '${w.online} online', '${w.online} en línea'),
  builder: (ctx) {
    final theme = Theme.of(ctx);
    final names = {for (final c in w.channels) c.$1: c.$2};
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      children: [
        for (final m in w.members)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                _Avatar(member: m, size: 34),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(m.name, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                      if (m.activity != null || m.channelId != null)
                        Text(
                          [
                            if (m.channelId != null && names[m.channelId] != null) '🔊 ${names[m.channelId]}',
                            if (m.activity != null) '${tr(ctx, 'Playing', 'Jugando')} ${m.activity}',
                          ].join(' · '),
                          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        if (w.online > w.members.length)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              tr(ctx, 'Discord shares up to ${w.members.length} people in the widget.', 'Discord muestra hasta ${w.members.length} personas en el widget.'),
              style: theme.textTheme.bodySmall,
            ),
          ),
      ],
    );
  },
);

// ───────────────────────────── Invite links ─────────────────────────────

/// A discord.gg invite shared in a post, board, chat, …: the server, how
/// many are online, and Join.
class DiscordInviteCard extends ConsumerWidget {
  const DiscordInviteCard({super.key, required this.code, this.onDark = false});
  final String code;
  final bool onDark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final inv = ref.watch(discordInviteProvider(code));
    final fg = onDark ? Colors.white : theme.colorScheme.onSurface;
    final dim = onDark ? Colors.white70 : theme.colorScheme.onSurfaceVariant;
    final i = inv.value;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: onDark ? Colors.black45 : theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: discordBlurple.withValues(alpha: .5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr(context, 'You\'ve been invited to a Discord server', 'Te invitaron a un servidor de Discord'),
              style: theme.textTheme.labelSmall?.copyWith(color: dim, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Row(
            children: [
              DiscordServerIcon(name: i?.name ?? 'Discord', url: i?.iconUrl, size: 44),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(i?.name ?? (inv.hasError ? 'discord.gg/$code' : '…'), maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(color: fg, fontWeight: FontWeight.w700)),
                    if (i != null && i.online != null)
                      Text(
                        [
                          tr(context, '${i.online} online', '${i.online} en línea'),
                          if (i.members != null) tr(context, '${i.members} members', '${i.members} miembros'),
                        ].join(' · '),
                        style: theme.textTheme.bodySmall?.copyWith(color: dim),
                      )
                    else if (inv.hasError)
                      Text(_errorText(context, inv.error!), style: theme.textTheme.bodySmall?.copyWith(color: dim)),
                  ],
                ),
              ),
              PrismButton(
                label: tr(context, 'Join', 'Unirse'),
                tone: PrismButtonTone.filled,
                density: PrismControlDensity.compact,
                onPressed: () => _open(_inviteUrl(code)),
              ),
            ],
          ),
          if (i?.description != null) ...[
            const SizedBox(height: 8),
            Text(i!.description!, maxLines: 3, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: fg)),
          ],
        ],
      ),
    );
  }
}
