import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:prism_plurality/domain/models/contact.dart';
import 'package:prism_plurality/features/boards/providers/board_posts_providers.dart';
import 'package:prism_plurality/features/care/care_data.dart';
import 'package:prism_plurality/features/contacts/providers/contact_providers.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/headmates/headmate_tools.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/safety_plan/safety_plan.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

const signalEmojis = ['🌧️', '🫧', '🌑', '🕯️', '🧸', '🐢', '🌊', '🍂', '🔴', '🟡', '💙', '🫶'];

String defaultSignalMessage(BuildContext c) => tr(
  c,
  'I’m not OK right now and can’t explain. Please check on me gently.',
  'No estoy bien ahora mismo y no puedo explicarlo. Por favor, mira cómo estoy con calma.',
);

/// Sends a quiet signal, starting from [memberId] or the current fronter.
Future<void> showSendSignal(BuildContext context, {String? memberId}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _SendSheet(scroll: scroll, memberId: memberId),
);

class _SendSheet extends ConsumerStatefulWidget {
  const _SendSheet({required this.scroll, this.memberId});
  final ScrollController scroll;
  final String? memberId;
  @override
  ConsumerState<_SendSheet> createState() => _SendSheetState();
}

class _SendSheetState extends ConsumerState<_SendSheet> {
  late String? _from = widget.memberId ?? ref.read(currentFronterProvider).value?.id;
  bool _sending = false;
  bool _sent = false;

  Future<void> _send(QuietSignal? sig) async {
    if (_sending) return;
    setState(() => _sending = true);
    final from = _from;
    final message = sig?.message ?? defaultSignalMessage(context);
    final emoji = sig?.emoji ?? '🌧️';
    final headmates = sig?.headmates ?? const <String>[];
    final contacts = [
      for (final c in ref.read(contactsProvider).value ?? const <Contact>[])
        if ((sig?.contacts ?? const []).contains(c.id) && c.phones.isNotEmpty) c,
    ];
    // Board posts so headmates see it when they front.
    if (from != null) {
      final board = ref.read(memberBoardPostNotifierProvider.notifier);
      final body = '$emoji ${sig?.word ?? ''}\n$message'.trim();
      for (final h in headmates) {
        if (h == from) continue;
        try {
          await board.createPost(targetMemberId: h, authorId: from, audience: 'private', title: tr(context, 'Quiet signal', 'Señal silenciosa'), body: body);
        } catch (_) {}
      }
    }
    await ref.read(trackerNotifierProvider.notifier).create(
      kind: CareKind.signalSent,
      memberId: from,
      occurredAt: DateTime.now(),
      fields: {'emoji': emoji, 'word': sig?.word, 'message': message, 'headmates': headmates, 'contactCount': contacts.length},
      isPrivate: true,
    );
    if (contacts.isNotEmpty) {
      final uri = Uri(scheme: 'sms', path: contacts.map((c) => c.phones.first).join(','), queryParameters: {'body': message});
      try {
        await launchUrl(uri);
      } catch (_) {}
    }
    if (mounted) {
      setState(() {
        _sending = false;
        _sent = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final signals = ref.watch(quietSignalsProvider);
    final names = ref.watch(memberNameMapProvider);
    final sig = signals[_from];
    final color = sig?.color == null ? cs.primary : Color(sig!.color!);
    final contacts = [
      for (final c in ref.watch(contactsProvider).value ?? const <Contact>[])
        if ((sig?.contacts ?? const []).contains(c.id)) c,
    ];
    final heads = [for (final h in sig?.headmates ?? const <String>[]) names[h] ?? '?'].join(', ');
    return SafeArea(
      child: Column(
        children: [
          PrismSheetTopBar(title: tr(context, 'Quiet signal', 'Señal silenciosa')),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  controller: widget.scroll,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                  children: [
                    if (_sent) ...[
                      const SizedBox(height: 24),
                      Center(child: Text(sig?.emoji ?? '🌧️', style: const TextStyle(fontSize: 56))),
                      const SizedBox(height: 12),
                      Text(tr(context, 'Sent. You don’t have to explain anything.', 'Enviada. No tienes que explicar nada.'), textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 20),
                      PrismButton(
                        label: tr(context, 'Open my support plan', 'Abrir mi plan de apoyo'),
                        icon: PhosphorIcons.lifebuoy(),
                        expanded: true,
                        onPressed: () => openSafetyPlans(context, memberId: _from),
                      ),
                      const SizedBox(height: 8),
                      PrismButton(label: tr(context, 'Close', 'Cerrar'), expanded: true, onPressed: () => Navigator.of(context).pop()),
                    ] else ...[
                      HmLabel(tr(context, 'From', 'De'), top: 0),
                      HmMemberChips(selected: {?_from}, multi: false, onChanged: (v) => setState(() => _from = v.firstOrNull)),
                      const SizedBox(height: 16),
                      HubCard(
                        child: Column(
                          children: [
                            Text(sig?.emoji ?? '🌧️', style: const TextStyle(fontSize: 48)),
                            if (sig?.word case final w?) Text(w, style: theme.textTheme.titleLarge?.copyWith(color: color, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 8),
                            Text(sig?.message ?? defaultSignalMessage(context), textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        [
                          if (heads.isNotEmpty)
                            tr(context, 'Goes to the boards of $heads.', 'Va a los tablones de $heads.'),
                          if (contacts.isNotEmpty)
                            tr(context, 'Opens a text to ${contacts.map((c) => c.displayName).join(', ')}.', 'Abre un mensaje para ${contacts.map((c) => c.displayName).join(', ')}.'),
                          if ((sig?.headmates ?? const []).isEmpty && contacts.isEmpty)
                            tr(context, 'No one is set up to get it yet; it will only be logged here. Set it up below.', 'Aún no hay nadie configurado; solo se registrará aquí. Configúralo abajo.'),
                        ].join(' '),
                        style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(height: 16),
                      PrismButton(
                        label: tr(context, 'Send', 'Enviar'),
                        icon: PhosphorIcons.paperPlaneTilt(),
                        tone: PrismButtonTone.filled,
                        expanded: true,
                        enabled: !_sending,
                        onPressed: () => _send(sig),
                      ),
                      if (_from != null) ...[
                        const SizedBox(height: 8),
                        PrismButton(
                          label: tr(context, 'Set up this signal', 'Configurar esta señal'),
                          icon: PhosphorIcons.pencilSimple(),
                          expanded: true,
                          onPressed: () => showSignalSetup(context, _from!),
                        ),
                      ],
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

/// Sets up one headmate's quiet signal.
Future<void> showSignalSetup(BuildContext context, String memberId) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _SetupSheet(scroll: scroll, memberId: memberId),
);

class _SetupSheet extends ConsumerStatefulWidget {
  const _SetupSheet({required this.scroll, required this.memberId});
  final ScrollController scroll;
  final String memberId;
  @override
  ConsumerState<_SetupSheet> createState() => _SetupSheetState();
}

class _SetupSheetState extends ConsumerState<_SetupSheet> {
  late final QuietSignal? _e = ref.read(quietSignalsProvider)[widget.memberId];
  late String _emoji = _e?.emoji ?? signalEmojis.first;
  late int? _color = _e?.color;
  late final _word = TextEditingController(text: _e?.word ?? '');
  late final _message = TextEditingController(text: _e?.message ?? '');
  late Set<String> _headmates = {...?_e?.headmates};
  late final Set<String> _contacts = {...?_e?.contacts};
  bool _saving = false;

  static const _colors = [0xFF7FA7D9, 0xFF9C8BD6, 0xFF6FB7A2, 0xFFE0A458, 0xFFD97F7F, 0xFF8F9BA8];

  @override
  void dispose() {
    _word.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final fields = {
      'emoji': _emoji,
      'color': _color,
      'word': _word.text.trim().isEmpty ? null : _word.text.trim(),
      'message': _message.text.trim().isEmpty ? null : _message.text.trim(),
      'headmates': [..._headmates],
      'contacts': [..._contacts],
    };
    final n = ref.read(trackerNotifierProvider.notifier);
    final e = _e;
    if (e == null) {
      await n.create(kind: CareKind.signal, memberId: widget.memberId, fields: fields, isPrivate: true);
    } else {
      await n.save(e.record.withFields(fields));
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final contacts = [for (final c in ref.watch(contactsProvider).value ?? const <Contact>[]) if (c.phones.isNotEmpty) c]
      ..sort((a, b) => (b.isFavorite ? 1 : 0) - (a.isFavorite ? 1 : 0));
    final name = ref.watch(memberNameMapProvider)[widget.memberId] ?? '';
    return SafeArea(
      child: Column(
        children: [
          HmSheetBar(title: tr(context, '$name’s quiet signal', 'Señal silenciosa de $name'), canSave: !_saving, onSave: _save),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  controller: widget.scroll,
                  padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 32),
                  children: [
                    Text(
                      tr(context, 'A way to say “I’m not OK” without explaining. Pick something that means it to you.', 'Una forma de decir “no estoy bien” sin explicar. Elige algo que lo signifique para ti.'),
                      style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                    ),
                    HmLabel(tr(context, 'Symbol', 'Símbolo')),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final e in signalEmojis)
                          PrismChip(label: e, selected: _emoji == e, onTap: () => setState(() => _emoji = e)),
                      ],
                    ),
                    HmLabel(tr(context, 'Colour', 'Color')),
                    Wrap(
                      spacing: 10,
                      children: [
                        for (final c in _colors)
                          GestureDetector(
                            onTap: () => setState(() => _color = _color == c ? null : c),
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: Color(c),
                                shape: BoxShape.circle,
                                border: Border.all(color: _color == c ? cs.onSurface : Colors.transparent, width: 2.5),
                              ),
                            ),
                          ),
                      ],
                    ),
                    HmLabel(tr(context, 'Word (optional)', 'Palabra (opcional)')),
                    PrismTextField(controller: _word, hintText: tr(context, 'e.g. Raincloud', 'p. ej. Nube'), textCapitalization: TextCapitalization.sentences),
                    HmLabel(tr(context, 'Message', 'Mensaje')),
                    PrismTextField(controller: _message, hintText: defaultSignalMessage(context), maxLines: 3, minLines: 2, textCapitalization: TextCapitalization.sentences),
                    HmLabel(tr(context, 'Headmates who get it on their board', 'Headmates que lo reciben en su tablón')),
                    HmMemberChips(selected: _headmates, exclude: {widget.memberId}, onChanged: (v) => setState(() => _headmates = v)),
                    HmLabel(tr(context, 'Trusted people to text', 'Personas de confianza para escribir')),
                    if (contacts.isEmpty)
                      Text(tr(context, 'Contacts with a phone number appear here.', 'Aquí aparecen los contactos con teléfono.'), style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant))
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final c in contacts)
                            PrismChip(
                              label: c.displayName,
                              selected: _contacts.contains(c.id),
                              onTap: () => setState(() => _contacts.contains(c.id) ? _contacts.remove(c.id) : _contacts.add(c.id)),
                            ),
                        ],
                      ),
                    const SizedBox(height: 8),
                    Text(
                      tr(context, 'Texts open in your messaging app so you can check before sending.', 'Los mensajes se abren en tu app de mensajes para revisarlos antes de enviar.'),
                      style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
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

/// Marks a signal as seen by the current fronter.
Future<void> acknowledgeSignal(WidgetRef ref, SentSignal s) async {
  final me = ref.read(currentFronterProvider).value?.id ?? 'system';
  final seen = {for (final e in s.seenBy.entries) e.key: e.value.toUtc().toIso8601String(), me: DateTime.now().toUtc().toIso8601String()};
  await ref.read(trackerNotifierProvider.notifier).save(s.record.withFields({'seenBy': seen}));
}

/// Unanswered signals, for the top of Home.
class OpenSignalsBanner extends ConsumerWidget {
  const OpenSignalsBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(openSignalsProvider);
    if (open.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final names = ref.watch(memberNameMapProvider);
    final time = DateFormat.jm(context.dateLocale);
    return Column(
      children: [
        for (final s in open.take(2))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: HubCard(
              child: Row(
                children: [
                  Text(s.emoji, style: const TextStyle(fontSize: 30)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr(context, '${names[s.from] ?? 'Someone'} sent a quiet signal', '${names[s.from] ?? 'Alguien'} envió una señal silenciosa'),
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text('${time.format(s.at)} · ${s.message ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  PrismButton(
                    label: tr(context, 'I see you', 'Te veo'),
                    density: PrismControlDensity.compact,
                    tone: PrismButtonTone.filled,
                    onPressed: () => acknowledgeSignal(ref, s),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Signals set up per headmate, and the ones sent recently.
class QuietSignalView extends ConsumerWidget {
  const QuietSignalView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final signals = ref.watch(quietSignalsProvider);
    final sent = ref.watch(sentSignalsProvider);
    final names = ref.watch(memberNameMapProvider);
    final members = hmMembers(ref);
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    final df = DateFormat.MMMEd(context.dateLocale).add_jm();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(context, 'Each headmate can have a symbol, colour or word that means “I’m not OK”. Sending it lets chosen headmates and trusted people know, without having to explain.', 'Cada headmate puede tener un símbolo, color o palabra que signifique “no estoy bien”. Al enviarla, avisa a headmates y personas de confianza sin tener que explicar.'),
          style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        PrismButton(
          label: tr(context, 'Send a quiet signal', 'Enviar una señal silenciosa'),
          icon: PhosphorIcons.paperPlaneTilt(),
          tone: PrismButtonTone.filled,
          expanded: true,
          onPressed: () => showSendSignal(context),
        ),
        const SizedBox(height: 12),
        const OpenSignalsBanner(),
        HubCard(
          title: tr(context, 'Signals', 'Señales'),
          icon: PhosphorIcons.bellSimpleRinging(),
          child: Column(
            children: [
              for (final m in members)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: HubInset(
                    onTap: () => showSignalSetup(context, m.id),
                    child: Row(
                      children: [
                        SizedBox(width: 34, child: signals[m.id] == null ? Icon(PhosphorIcons.bellSimpleSlash(), size: 20, color: cs.onSurfaceVariant) : Text(signals[m.id]!.emoji, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22))),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(memberLabel(m, preferDisplayName: prefer), style: theme.textTheme.bodyLarge),
                              Text(
                                signals[m.id] == null
                                    ? tr(context, 'Not set up', 'Sin configurar')
                                    : [
                                        ?signals[m.id]!.word,
                                        tr(context, '${signals[m.id]!.headmates.length} headmate${signals[m.id]!.headmates.length == 1 ? '' : 's'} · ${signals[m.id]!.contacts.length} ${signals[m.id]!.contacts.length == 1 ? 'person' : 'people'}', '${signals[m.id]!.headmates.length} headmate${signals[m.id]!.headmates.length == 1 ? '' : 's'} · ${signals[m.id]!.contacts.length} persona${signals[m.id]!.contacts.length == 1 ? '' : 's'}'),
                                      ].join(' · '),
                                style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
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
        if (sent.isNotEmpty) ...[
          const SizedBox(height: 12),
          HubCard(
            title: tr(context, 'Recently sent', 'Enviadas recientemente'),
            icon: PhosphorIcons.clockCounterClockwise(),
            child: Column(
              children: [
                for (final s in sent.take(10))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Text(s.emoji, style: const TextStyle(fontSize: 20)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${names[s.from] ?? '?'} · ${df.format(s.at)}', style: theme.textTheme.bodyMedium),
                              Text(
                                s.seenBy.isEmpty
                                    ? tr(context, 'Not answered yet', 'Sin respuesta aún')
                                    : tr(context, 'Seen by ${s.seenBy.keys.map((k) => names[k] ?? tr(context, 'the system', 'el sistema')).join(', ')}', 'Visto por ${s.seenBy.keys.map((k) => names[k] ?? tr(context, 'the system', 'el sistema')).join(', ')}'),
                                style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
