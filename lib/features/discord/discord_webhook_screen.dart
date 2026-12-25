import 'package:prism_plurality/features/discord/discord_presence.dart' show DiscordShow, currentFronters;
import 'package:prism_plurality/features/discord/discord_webhooks.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/headmates/headmate_tools.dart' show HmLabel, HmSheetBar;
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/member_dropdown.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

String discordHookError(BuildContext context, String? code) => switch (code) {
  'gone' => tr(context, 'This webhook was deleted in Discord. Paste a new link.', 'Este webhook se borró en Discord. Pega un enlace nuevo.'),
  'rate_limited' => tr(context, 'Discord asked to slow down; Prism tries again shortly', 'Discord pidió esperar; Prism lo reintenta pronto'),
  'offline' => tr(context, 'Couldn\'t reach Discord; Prism tries again when it can', 'No se pudo conectar con Discord; Prism lo reintentará'),
  'rejected' => tr(context, 'Discord turned the message down', 'Discord rechazó el mensaje'),
  'nothing' => tr(context, 'Nothing to send: nobody\'s fronting and "Nobody logged" is off', 'Nada que enviar: no hay nadie al frente y «Nadie registrado» está desactivado'),
  null => '',
  _ => tr(context, 'Couldn\'t send', 'No se pudo enviar'),
};

String _ago(BuildContext context, DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return tr(context, 'just now', 'ahora mismo');
  if (d.inHours < 1) return tr(context, '${d.inMinutes} min ago', 'hace ${d.inMinutes} min');
  if (d.inDays < 1) return tr(context, '${d.inHours} h ago', 'hace ${d.inHours} h');
  return tr(context, '${d.inDays} d ago', 'hace ${d.inDays} d');
}

/// Settings › Discord: channels that show who's fronting.
class DiscordWebhooksCard extends ConsumerWidget {
  const DiscordWebhooksCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final hooks = ref.watch(discordHooksProvider);
    return HubCard(
      title: tr(context, 'Fronting status in a channel', 'Estado del frente en un canal'),
      icon: PhosphorIcons.hash(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr(
              context,
              'Prism posts who\'s fronting to a Discord channel, through a webhook. Keep one status message that updates on every switch, or post each switch as a log. Works from your phone, no bot needed.',
              'Prism publica quién está al frente en un canal de Discord mediante un webhook. Un mensaje de estado que se actualiza en cada cambio, o un mensaje por cambio como registro. Funciona desde el móvil, sin bot.',
            ),
            style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          for (final h in hooks)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: HubInset(
                onTap: () => showDiscordHookEditor(context, hook: h),
                child: Row(
                  children: [
                    Icon(h.mode == DiscordHookMode.edit ? PhosphorIcons.pushPin() : PhosphorIcons.listBullets(), size: 22, color: cs.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(h.name.isEmpty ? tr(context, 'Discord channel', 'Canal de Discord') : h.name,
                              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                          Text(
                            h.lastError != null
                                ? discordHookError(context, h.lastError)
                                : [
                                    h.mode == DiscordHookMode.edit
                                        ? tr(context, 'Status message', 'Mensaje de estado')
                                        : tr(context, 'Switch log', 'Registro de cambios'),
                                    if (h.lastSent != null) tr(context, 'updated ${_ago(context, h.lastSent!)}', 'actualizado ${_ago(context, h.lastSent!)}'),
                                  ].join(' · '),
                            style: theme.textTheme.bodySmall?.copyWith(color: h.lastError != null ? cs.error : cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      value: h.enabled,
                      onChanged: (v) {
                        ref.read(discordHooksProvider.notifier).patch(h.id, (x) => x.copyWith(enabled: v));
                      },
                    ),
                  ],
                ),
              ),
            ),
          HubDashedButton(
            label: tr(context, 'Add a channel', 'Añadir un canal'),
            icon: PhosphorIcons.plus(),
            onTap: () => showDiscordHookEditor(context),
          ),
        ],
      ),
    );
  }
}

Future<void> showDiscordHookEditor(BuildContext context, {DiscordHook? hook}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _HookSheet(scroll: scroll, hook: hook),
);

class _HookSheet extends ConsumerStatefulWidget {
  const _HookSheet({required this.scroll, this.hook});
  final ScrollController scroll;
  final DiscordHook? hook;

  @override
  ConsumerState<_HookSheet> createState() => _HookSheetState();
}

class _HookSheetState extends ConsumerState<_HookSheet> {
  late final _name = TextEditingController(text: widget.hook?.name ?? '');
  final _url = TextEditingController();
  late final _text = TextEditingController(text: widget.hook?.text ?? '');
  late final _username = TextEditingController(text: widget.hook?.username ?? '');
  late String _mode = widget.hook?.mode ?? DiscordHookMode.edit;
  late String _show = widget.hook?.show ?? DiscordShow.names;
  late Set<String> _hidden = widget.hook?.hidden ?? const {};
  late bool _avatars = widget.hook?.avatars ?? true;
  late bool _nobody = widget.hook?.postNobody ?? true;
  bool _help = false;
  bool _sending = false;

  bool get _isNew => widget.hook == null;
  bool get _urlOk => isDiscordWebhookUrl(_url.text);
  bool get _canSave => _isNew ? _urlOk : (_url.text.trim().isEmpty || _urlOk);

  @override
  void initState() {
    super.initState();
    _help = _isNew;
  }

  @override
  void dispose() {
    _name.dispose();
    _url.dispose();
    _text.dispose();
    _username.dispose();
    super.dispose();
  }

  DiscordHook _build() {
    final base = widget.hook ?? DiscordHook(id: DiscordHooksNotifier.newId());
    final modeChanged = widget.hook != null && widget.hook!.mode != _mode;
    final newUrl = _url.text.trim().isNotEmpty;
    return base.copyWith(
      name: _name.text.trim(),
      mode: _mode,
      show: _show,
      hidden: _hidden,
      text: _text.text,
      username: _username.text.trim(),
      avatars: _avatars,
      postNobody: _nobody,
      // A new link (another channel) or mode starts a fresh message.
      messageId: newUrl || modeChanged ? () => null : null,
      lastKey: () => null,
      lastError: newUrl ? () => null : null,
    );
  }

  Future<DiscordHook> _store() async {
    final h = _build();
    await ref.read(discordHooksProvider.notifier).put(h, url: _url.text.trim().isEmpty ? null : _url.text.trim());
    return h;
  }

  Future<void> _save() async {
    final h = await _store();
    // Post the current status straight away.
    if (h.enabled) ref.read(discordHookRunnerProvider).schedule(const Duration(milliseconds: 300));
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _test() async {
    setState(() => _sending = true);
    final h = await _store();
    final err = await ref.read(discordHookRunnerProvider).send(h.id, force: true);
    if (!mounted) return;
    setState(() => _sending = false);
    if (err == null) {
      PrismToast.success(context, message: tr(context, 'Sent! Check the channel.', '¡Enviado! Mira el canal.'));
    } else {
      PrismToast.error(context, message: discordHookError(context, err));
    }
  }

  Future<void> _delete() async {
    final ok = await PrismDialog.confirm(
      context: context,
      title: tr(context, 'Remove this channel?', '¿Quitar este canal?'),
      message: tr(
        context,
        'Prism stops posting here and forgets the link. Messages already posted stay in Discord.',
        'Prism deja de publicar aquí y olvida el enlace. Los mensajes ya publicados se quedan en Discord.',
      ),
      confirmLabel: tr(context, 'Remove', 'Quitar'),
      cancelLabel: tr(context, 'Cancel', 'Cancelar'),
      destructive: true,
    );
    if (!ok) return;
    await ref.read(discordHooksProvider.notifier).remove(widget.hook!.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant);
    final members = ref.watch(allMembersProvider).value ?? const [];
    final (fronting, since) = currentFronters(ref.watch(activeSessionsProvider).value ?? const [], {for (final m in members) m.id: m});
    final preview = discordWebhookMessage(
      hook: _build(),
      fronting: fronting,
      since: since,
      spanish: Localizations.localeOf(context).languageCode == 'es',
    );
    final urlText = _url.text.trim();

    return SafeArea(
      child: Column(
        children: [
          HmSheetBar(
            title: _isNew ? tr(context, 'Add a Discord channel', 'Añadir un canal de Discord') : (widget.hook!.name.isEmpty ? 'Discord' : widget.hook!.name),
            canSave: _canSave,
            onSave: _save,
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  controller: widget.scroll,
                  padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 32),
                  children: [
                    HmLabel(tr(context, 'Webhook link', 'Enlace del webhook')),
                    PrismTextField(
                      controller: _url,
                      hintText: _isNew
                          ? 'https://discord.com/api/webhooks/…'
                          : tr(context, 'Saved on this device. Paste a new one to replace it.', 'Guardado en este dispositivo. Pega otro para cambiarlo.'),
                      keyboardType: TextInputType.url,
                      errorText: urlText.isNotEmpty && !_urlOk
                          ? tr(context, 'That isn\'t a Discord webhook link', 'Eso no es un enlace de webhook de Discord')
                          : null,
                      onChanged: (_) => setState(() {}),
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
                            '1. In Discord, hover the channel (or long-press it on your phone) › Edit Channel.\n'
                                '2. Integrations › Webhooks › New Webhook. Give it a name and picture if you like.\n'
                                '3. Copy Webhook URL and paste it here.\n'
                                'You need "Manage Webhooks" in that server (you have it in your own server). '
                                'Anyone with the link can post in the channel, so Prism keeps it in this device\'s secure storage and never syncs or shares it.',
                            '1. En Discord, pasa el ratón por el canal (o mantenlo pulsado en el móvil) › Editar canal.\n'
                                '2. Integraciones › Webhooks › Nuevo webhook. Ponle nombre y foto si quieres.\n'
                                '3. Copiar URL del webhook y pégala aquí.\n'
                                'Necesitas «Gestionar webhooks» en ese servidor (en el tuyo lo tienes). '
                                'Cualquiera con el enlace puede publicar en el canal, así que Prism lo guarda en el almacenamiento seguro de este dispositivo y nunca lo sincroniza ni lo comparte.',
                          ),
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    HmLabel(tr(context, 'Name in Prism', 'Nombre en Prism')),
                    PrismTextField(controller: _name, hintText: '#front-status', onChanged: (_) => setState(() {})),
                    const SizedBox(height: 14),
                    HmLabel(tr(context, 'How', 'Cómo')),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        PrismChip(
                          label: tr(context, '📌 One status message, kept up to date', '📌 Un mensaje de estado, siempre al día'),
                          selected: _mode == DiscordHookMode.edit,
                          onTap: () => setState(() => _mode = DiscordHookMode.edit),
                        ),
                        PrismChip(
                          label: tr(context, '📜 A new message for every switch', '📜 Un mensaje nuevo en cada cambio'),
                          selected: _mode == DiscordHookMode.post,
                          onTap: () => setState(() => _mode = DiscordHookMode.post),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _mode == DiscordHookMode.edit
                          ? tr(context, 'Tip: pin the message in the channel so it\'s always at hand.', 'Consejo: fija el mensaje en el canal para tenerlo siempre a mano.')
                          : tr(context, 'Good for a log channel. Quick corrections within a few seconds are sent once.', 'Ideal para un canal de registro. Las correcciones rápidas se envían una sola vez.'),
                      style: muted,
                    ),
                    const SizedBox(height: 14),
                    HmLabel(tr(context, 'Show', 'Mostrar')),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final (id, en, es) in [
                          (DiscordShow.names, 'Names', 'Nombres'),
                          (DiscordShow.count, 'How many', 'Cuántos'),
                          (DiscordShow.text, 'Only my text', 'Solo mi texto'),
                        ])
                          PrismChip(label: tr(context, en, es), selected: _show == id, onTap: () => setState(() => _show = id)),
                      ],
                    ),
                    if (_show == DiscordShow.names) ...[
                      const SizedBox(height: 10),
                      MemberDropdown.multi(
                        label: tr(context, 'Never name in this channel', 'Nunca nombrar en este canal'),
                        noneLabel: tr(context, 'Nobody hidden', 'Nadie oculto'),
                        selected: _hidden,
                        onChanged: (v) => setState(() => _hidden = v),
                      ),
                      PrismSwitchRow(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        title: tr(context, 'Show their picture', 'Mostrar su foto'),
                        subtitle: tr(context, 'Pictures from PluralKit', 'Fotos de PluralKit'),
                        value: _avatars,
                        onChanged: (v) => setState(() => _avatars = v),
                      ),
                    ],
                    const SizedBox(height: 6),
                    PrismTextField(
                      controller: _text,
                      labelText: _show == DiscordShow.text ? tr(context, 'Your text', 'Tu texto') : tr(context, 'Footer (optional)', 'Pie (opcional)'),
                      hintText: tr(context, 'e.g. 🌈 the Starlight system', 'p. ej. 🌈 el sistema Starlight'),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 10),
                    PrismTextField(
                      controller: _username,
                      labelText: tr(context, 'Posted as (optional)', 'Publicado como (opcional)'),
                      hintText: tr(context, 'Prism', 'Prism'),
                      onChanged: (_) => setState(() {}),
                    ),
                    PrismSwitchRow(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      title: tr(context, 'Say "Nobody logged" when nobody is', 'Decir «Nadie registrado» cuando no hay nadie'),
                      value: _nobody,
                      onChanged: (v) => setState(() => _nobody = v),
                    ),
                    const SizedBox(height: 8),
                    HmLabel(tr(context, 'Preview', 'Vista previa')),
                    DiscordWebhookPreview(message: preview),
                    const SizedBox(height: 16),
                    PrismButton(
                      label: tr(context, 'Send it now', 'Enviar ahora'),
                      icon: PhosphorIcons.paperPlaneTilt(),
                      tone: PrismButtonTone.outlined,
                      expanded: true,
                      enabled: _canSave && (!_isNew || _urlOk),
                      isLoading: _sending,
                      onPressed: _test,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      tr(
                        context,
                        'Prism posts from this device when it notices a switch, including switches synced from your other devices. Set a channel up on one device only, or each device keeps its own message.',
                        'Prism publica desde este dispositivo cuando nota un cambio, incluidos los sincronizados desde tus otros dispositivos. Configura cada canal en un solo dispositivo, o cada uno tendrá su propio mensaje.',
                      ),
                      style: muted,
                    ),
                    if (!_isNew) ...[
                      const SizedBox(height: 16),
                      PrismButton(
                        label: tr(context, 'Remove this channel', 'Quitar este canal'),
                        icon: PhosphorIcons.trash(),
                        tone: PrismButtonTone.destructive,
                        expanded: true,
                        onPressed: _delete,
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
}

/// Roughly how the post looks in Discord.
class DiscordWebhookPreview extends StatelessWidget {
  const DiscordWebhookPreview({super.key, required this.message});
  final Map<String, Object?>? message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const bg = Color(0xFF313338);
    const dim = Color(0xFFB5BAC1);
    final m = message;
    if (m == null) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
        child: Text(tr(context, 'Nothing is posted while nobody\'s fronting', 'No se publica nada mientras no haya nadie'),
            style: theme.textTheme.bodySmall?.copyWith(color: dim)),
      );
    }
    final e = ((m['embeds'] as List).first as Map).cast<String, Object?>();
    final color = Color(0xFF000000 | (e['color'] as int? ?? 0x5865F2));
    final thumb = (e['thumbnail'] as Map?)?['url'] as String?;
    final footer = (e['footer'] as Map?)?['text'] as String?;
    // Discord's markdown, roughly: bold names, live times.
    String plain(String s) => s
        .replaceAll('**', '')
        .replaceAllMapped(RegExp(r'\\(.)'), (x) => x[1]!)
        .replaceAllMapped(RegExp(r'<t:(\d+):([tR])>'), (x) {
          final t = DateTime.fromMillisecondsSinceEpoch(int.parse(x[1]!) * 1000);
          if (x[2] == 't') return TimeOfDay.fromDateTime(t).format(context);
          final d = DateTime.now().difference(t);
          return d.inHours >= 1 ? tr(context, '${d.inHours} hours ago', 'hace ${d.inHours} horas') : tr(context, '${d.inMinutes} minutes ago', 'hace ${d.inMinutes} minutos');
        });
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(color: Color(0xFF5865F2), shape: BoxShape.circle),
            child: Icon(PhosphorIcons.sparkle(), color: Colors.white, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(child: Text('${m['username']}', style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w700))),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(color: const Color(0xFF5865F2), borderRadius: BorderRadius.circular(3)),
                      child: const Text('APP', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF2B2D31),
                    borderRadius: BorderRadius.circular(4),
                    border: Border(left: BorderSide(color: color, width: 4)),
                  ),
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${e['title']}', style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            Text(plain('${e['description']}'), style: theme.textTheme.bodySmall?.copyWith(color: const Color(0xFFDBDEE1), height: 1.4)),
                            if (footer != null) ...[
                              const SizedBox(height: 8),
                              Text(footer, style: theme.textTheme.labelSmall?.copyWith(color: dim)),
                            ],
                          ],
                        ),
                      ),
                      if (thumb != null) ...[
                        const SizedBox(width: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.network(thumb, width: 56, height: 56, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox(width: 56, height: 56)),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
