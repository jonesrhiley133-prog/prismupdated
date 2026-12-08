import 'package:prism_plurality/domain/models/models.dart';
import 'package:prism_plurality/features/calendar/providers/calendar_providers.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_plus_views.dart'
    show conversationLabel;
import 'package:prism_plurality/features/chat/chat_plus/chat_schedule_data.dart';
import 'package:prism_plurality/features/chat/providers/chat_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

String _when(BuildContext context, DateTime t) {
  final l = MaterialLocalizations.of(context);
  return '${l.formatMediumDate(t)} · ${l.formatTimeOfDay(TimeOfDay.fromDateTime(t))}';
}

String _time(BuildContext context, DateTime t) => MaterialLocalizations.of(
  context,
).formatTimeOfDay(TimeOfDay.fromDateTime(t));

List<String> _weekdayNames(BuildContext c) => tr(c, 'en', 'es') == 'es'
    ? const ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom']
    : const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String triggerLabel(BuildContext c, SchedTrigger t) => switch (t) {
  SchedTrigger.at => tr(c, 'Date and time', 'Fecha y hora'),
  SchedTrigger.delay => tr(c, 'After a delay', 'Tras un tiempo'),
  SchedTrigger.weekly => tr(c, 'Weekdays', 'Días de la semana'),
  SchedTrigger.monthly => tr(c, 'Every month', 'Cada mes'),
  SchedTrigger.yearly => tr(c, 'Every year', 'Cada año'),
  SchedTrigger.birthday => tr(c, 'On a birthday', 'En un cumpleaños'),
  SchedTrigger.event => tr(c, 'When an event starts', 'Al empezar un evento'),
  SchedTrigger.frontAny => tr(
    c,
    'Next recorded front change',
    'Próximo cambio de frente registrado',
  ),
  SchedTrigger.frontMember => tr(
    c,
    'When a headmate is next recorded fronting',
    'Cuando se registre al frente a un miembro',
  ),
  SchedTrigger.manual => tr(c, 'Manually', 'Manualmente'),
};

IconData triggerIcon(SchedTrigger t) => switch (t) {
  SchedTrigger.at => Icons.event_outlined,
  SchedTrigger.delay => Icons.timer_outlined,
  SchedTrigger.weekly => Icons.view_week_outlined,
  SchedTrigger.monthly => Icons.calendar_month_outlined,
  SchedTrigger.yearly => Icons.repeat_outlined,
  SchedTrigger.birthday => Icons.cake_outlined,
  SchedTrigger.event => Icons.event_available_outlined,
  SchedTrigger.frontAny => Icons.swap_horiz,
  SchedTrigger.frontMember => Icons.person_pin_outlined,
  SchedTrigger.manual => Icons.touch_app_outlined,
};

/// One line describing when [s] goes out.
String scheduleSummary(
  BuildContext c,
  ScheduledMessage s, {
  required Map<String, String> names,
  required Map<String, String> events,
}) {
  final at = s.at;
  final who = names[s.memberId] ?? tr(c, 'a headmate', 'un miembro');
  return switch (s.trigger) {
    SchedTrigger.at || SchedTrigger.delay =>
      at == null ? triggerLabel(c, s.trigger) : _when(c, at),
    SchedTrigger.weekly =>
      '${[for (final d in s.weekdays..sort()) _weekdayNames(c)[d - 1]].join(', ')}'
          '${at == null ? '' : ' · ${_time(c, at)}'}',
    SchedTrigger.monthly =>
      at == null
          ? triggerLabel(c, s.trigger)
          : tr(
              c,
              'Monthly on day ${at.day} · ${_time(c, at)}',
              'Cada mes el día ${at.day} · ${_time(c, at)}',
            ),
    SchedTrigger.yearly =>
      at == null
          ? triggerLabel(c, s.trigger)
          : '${tr(c, 'Every year', 'Cada año')} · ${MaterialLocalizations.of(c).formatShortMonthDay(at)} · ${_time(c, at)}',
    SchedTrigger.birthday => tr(
      c,
      "$who's birthday${at == null ? '' : ' · ${_time(c, at)}'}",
      'Cumpleaños de $who${at == null ? '' : ' · ${_time(c, at)}'}',
    ),
    SchedTrigger.event => tr(
      c,
      'When “${events[s.eventId] ?? '?'}” starts',
      'Cuando empiece «${events[s.eventId] ?? '?'}»',
    ),
    SchedTrigger.frontAny => tr(
      c,
      'Next time a front is recorded',
      'La próxima vez que se registre un frente',
    ),
    SchedTrigger.frontMember => tr(
      c,
      'Next time $who is recorded fronting',
      'La próxima vez que se registre a $who al frente',
    ),
    SchedTrigger.manual => tr(
      c,
      'Waiting for Send now',
      'Esperando a Enviar ahora',
    ),
  };
}

// ── Editor ───────────────────────────────────────────────────────────────────

/// Opens the scheduled-message editor. With [existing], edits it.
Future<void> showScheduleEditor(
  BuildContext context, {
  required String conversationId,
  String? authorId,
  ScheduledMessage? existing,
  String initialText = '',
}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => ScheduleEditor(
    conversationId: conversationId,
    authorId: authorId,
    existing: existing,
    initialText: initialText,
    scrollController: scroll,
  ),
);

class ScheduleEditor extends ConsumerStatefulWidget {
  const ScheduleEditor({
    super.key,
    required this.conversationId,
    this.authorId,
    this.existing,
    this.initialText = '',
    this.scrollController,
  });
  final String conversationId;
  final String? authorId;
  final ScheduledMessage? existing;
  final String initialText;
  final ScrollController? scrollController;

  @override
  ConsumerState<ScheduleEditor> createState() => _ScheduleEditorState();
}

const _delays = <int>[15, 60, 180, 720, 1440, 4320, 10080];

class _ScheduleEditorState extends ConsumerState<ScheduleEditor> {
  late final _text = TextEditingController(
    text: widget.existing?.text ?? widget.initialText,
  );
  late String? _author = widget.existing?.authorId ?? widget.authorId;
  late SchedTrigger _trigger = widget.existing?.trigger ?? SchedTrigger.at;
  late DateTime _date;
  late TimeOfDay _tod;
  int _delay = 60;
  late Set<int> _days = {...?widget.existing?.weekdays};
  late String? _member = widget.existing?.memberId;
  late String? _event = widget.existing?.eventId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final base =
        widget.existing?.at ?? DateTime.now().add(const Duration(hours: 1));
    _date = DateTime(base.year, base.month, base.day);
    _tod = TimeOfDay.fromDateTime(
      widget.existing?.at ?? DateTime(2000, 1, 1, base.hour, 0),
    );
    if (_trigger == SchedTrigger.delay) _trigger = SchedTrigger.at;
    if (_days.isEmpty) _days = {DateTime.now().weekday};
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  DateTime get _dateTime =>
      DateTime(_date.year, _date.month, _date.day, _tod.hour, _tod.minute);

  DateTime? get _at => switch (_trigger) {
    SchedTrigger.at ||
    SchedTrigger.monthly ||
    SchedTrigger.yearly ||
    SchedTrigger.weekly ||
    SchedTrigger.birthday => _dateTime,
    SchedTrigger.delay => DateTime.now().add(Duration(minutes: _delay)),
    _ => null,
  };

  String? _problem(Map<String, DateTime> birthdays) {
    if (_text.text.trim().isEmpty) {
      return tr(context, 'Write a message.', 'Escribe un mensaje.');
    }
    if (_author == null) {
      return tr(context, 'Choose who sends it.', 'Elige quién lo envía.');
    }
    switch (_trigger) {
      case SchedTrigger.at:
        if (!_dateTime.isAfter(DateTime.now())) {
          return tr(
            context,
            'Pick a time in the future.',
            'Elige un momento futuro.',
          );
        }
      case SchedTrigger.weekly:
        if (_days.isEmpty) {
          return tr(
            context,
            'Pick at least one day.',
            'Elige al menos un día.',
          );
        }
      case SchedTrigger.birthday:
        if (_member == null) {
          return tr(context, 'Choose whose birthday.', 'Elige de quién.');
        }
        if (!birthdays.containsKey(_member)) {
          return tr(
            context,
            'That headmate has no birthday on their profile.',
            'Ese miembro no tiene cumpleaños en su perfil.',
          );
        }
      case SchedTrigger.event:
        if (_event == null) {
          return tr(context, 'Choose an event.', 'Elige un evento.');
        }
      case SchedTrigger.frontMember:
        if (_member == null) {
          return tr(context, 'Choose a headmate.', 'Elige un miembro.');
        }
      default:
    }
    return null;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final a = ref.read(chatScheduleActionsProvider);
    final days = _trigger == SchedTrigger.weekly
        ? (_days.toList()..sort())
        : <int>[];
    final member =
        _trigger == SchedTrigger.birthday ||
            _trigger == SchedTrigger.frontMember
        ? _member
        : null;
    final event = _trigger == SchedTrigger.event ? _event : null;
    try {
      final e = widget.existing;
      if (e == null) {
        await a.create(
          conversationId: widget.conversationId,
          authorId: _author!,
          text: _text.text,
          trigger: _trigger,
          at: _at,
          weekdays: days,
          memberId: member,
          eventId: event,
        );
      } else {
        await a.update(
          e,
          text: _text.text,
          authorId: _author,
          trigger: _trigger,
          at: _at,
          weekdays: days,
          memberId: member,
          eventId: event,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop();
      PrismToast.show(
        context,
        message: _trigger == SchedTrigger.manual
            ? tr(context, 'Saved for later', 'Guardado para después')
            : tr(context, 'Message scheduled', 'Mensaje programado'),
      );
    } catch (err) {
      if (!mounted) return;
      setState(() => _saving = false);
      PrismToast.error(
        context,
        message: tr(context, 'Couldn’t save: $err', 'No se pudo guardar: $err'),
      );
    }
  }

  String _delayLabel(int m) {
    if (m < 60) return tr(context, '$m min', '$m min');
    if (m < 1440) return tr(context, '${m ~/ 60} h', '${m ~/ 60} h');
    if (m < 10080) {
      final d = m ~/ 1440;
      return tr(
        context,
        '$d day${d == 1 ? '' : 's'}',
        '$d día${d == 1 ? '' : 's'}',
      );
    }
    return tr(context, '1 week', '1 semana');
  }

  Widget _label(String s) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
    child: Text(s, style: Theme.of(context).textTheme.titleSmall),
  );

  Widget _note(String s, {IconData icon = Icons.info_outline}) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              s,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dateRow() => Builder(
    builder: (b) => PrismListRow(
      leading: const Icon(Icons.event_outlined),
      title: Text(
        _trigger == SchedTrigger.monthly
            ? tr(context, 'Starting', 'Desde')
            : tr(context, 'Date', 'Fecha'),
      ),
      trailing: Text(MaterialLocalizations.of(context).formatMediumDate(_date)),
      onTap: () async {
        final d = await showPrismDatePicker(
          context: context,
          anchorContext: b,
          initialDate: _date,
          firstDate: _trigger == SchedTrigger.at ? DateTime.now() : null,
        );
        if (d != null) setState(() => _date = d);
      },
    ),
  );

  Widget _timeRow() => Builder(
    builder: (b) => PrismListRow(
      leading: const Icon(Icons.schedule),
      title: Text(tr(context, 'Time', 'Hora')),
      trailing: Text(MaterialLocalizations.of(context).formatTimeOfDay(_tod)),
      onTap: () async {
        final t = await showPrismTimePicker(
          context: context,
          anchorContext: b,
          initialTime: _tod,
        );
        if (t != null) setState(() => _tod = t);
      },
    ),
  );

  Widget _memberSelect(List<Member> members, {bool birthdaysOnly = false}) {
    final birthdays = ref.watch(scheduleContextProvider).birthdays;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: PrismSelect<String>(
        value: _member,
        labelText: tr(context, 'Headmate', 'Miembro'),
        items: [
          for (final m in members)
            PrismSelectItem(
              value: m.id,
              label: m.name,
              subtitle: birthdaysOnly
                  ? (birthdays[m.id] == null
                        ? tr(context, 'No birthday set', 'Sin cumpleaños')
                        : MaterialLocalizations.of(
                            context,
                          ).formatShortMonthDay(birthdays[m.id]!))
                  : null,
              enabled: !birthdaysOnly || birthdays.containsKey(m.id),
            ),
        ],
        onChanged: (v) => setState(() => _member = v),
      ),
    );
  }

  List<Widget> _triggerFields(List<Member> members) {
    switch (_trigger) {
      case SchedTrigger.at:
        return [_dateRow(), _timeRow()];
      case SchedTrigger.delay:
        return [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in _delays)
                  PrismChip(
                    label: _delayLabel(m),
                    selected: _delay == m,
                    onTap: () => setState(() => _delay = m),
                  ),
              ],
            ),
          ),
          _note(
            tr(
              context,
              'Goes out around ${_when(context, DateTime.now().add(Duration(minutes: _delay)))}.',
              'Saldrá hacia ${_when(context, DateTime.now().add(Duration(minutes: _delay)))}.',
            ),
          ),
        ];
      case SchedTrigger.weekly:
        final names = _weekdayNames(context);
        return [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var d = 1; d <= 7; d++)
                  PrismChip(
                    label: names[d - 1],
                    selected: _days.contains(d),
                    onTap: () => setState(
                      () => _days.contains(d) ? _days.remove(d) : _days.add(d),
                    ),
                  ),
              ],
            ),
          ),
          _timeRow(),
        ];
      case SchedTrigger.monthly:
      case SchedTrigger.yearly:
        return [
          _dateRow(),
          _timeRow(),
          if (_trigger == SchedTrigger.monthly && _date.day > 28)
            _note(
              tr(
                context,
                'In shorter months it goes out on the last day.',
                'En meses más cortos sale el último día.',
              ),
            ),
        ];
      case SchedTrigger.birthday:
        return [
          _memberSelect(members, birthdaysOnly: true),
          _timeRow(),
          _note(
            tr(
              context,
              'Uses the birthday on their profile, every year. Feb 29 goes out on Feb 28 in other years.',
              'Usa el cumpleaños de su perfil, cada año. El 29 de feb. sale el 28 en otros años.',
            ),
          ),
        ];
      case SchedTrigger.event:
        final now = DateTime.now();
        final events =
            (ref.watch(calendarEventsProvider).value ?? const <CalendarEvent>[])
                .where((e) => e.startAt.isAfter(now))
                .toList()
              ..sort((a, b) => a.startAt.compareTo(b.startAt));
        if (events.isEmpty) {
          return [
            _note(
              tr(
                context,
                'There are no upcoming events in your Prism calendar.',
                'No hay eventos próximos en tu calendario de Prism.',
              ),
            ),
          ];
        }
        return [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: PrismSelect<String>(
              value: _event,
              labelText: tr(context, 'Event', 'Evento'),
              items: [
                for (final e in events.take(100))
                  PrismSelectItem(
                    value: e.id,
                    label: e.title,
                    subtitle: _when(context, e.startAt),
                  ),
              ],
              onChanged: (v) => setState(() => _event = v),
            ),
          ),
        ];
      case SchedTrigger.frontAny:
      case SchedTrigger.frontMember:
        return [
          if (_trigger == SchedTrigger.frontMember) _memberSelect(members),
          _note(
            tr(
              context,
              'Goes out when a front is recorded in Prism — by someone tapping it in, or by one of your automations. Prism can’t tell on its own who is fronting.',
              'Sale cuando se registra un frente en Prism, ya sea a mano o con una de tus automatizaciones. Prism no puede saber por sí solo quién está al frente.',
            ),
            icon: Icons.swap_horiz,
          ),
        ];
      case SchedTrigger.manual:
        return [
          _note(
            tr(
              context,
              'Kept ready in Scheduled messages. It is sent only when someone taps Send now.',
              'Se guarda en Mensajes programados. Solo se envía cuando alguien toca Enviar ahora.',
            ),
          ),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final members = (ref.watch(allMembersProvider).value ?? const <Member>[])
        .where((m) => m.isActive)
        .toList();
    final birthdays = ref.watch(scheduleContextProvider).birthdays;
    final problem = _problem(birthdays);
    return TrackerEditorScaffold(
      title: widget.existing == null
          ? tr(context, 'Schedule a message', 'Programar un mensaje')
          : tr(context, 'Edit scheduled message', 'Editar mensaje programado'),
      canSave: problem == null && !_saving,
      onSave: _save,
      scrollController: widget.scrollController,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: PrismTextField(
            controller: _text,
            hintText: tr(context, 'Message', 'Mensaje'),
            minLines: 3,
            maxLines: 8,
            onChanged: (_) => setState(() {}),
          ),
        ),
        _label(tr(context, 'Sent by', 'Lo envía')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: PrismSelect<String>(
            value: _author,
            hintText: tr(context, 'Choose a headmate', 'Elige un miembro'),
            items: [
              for (final m in members)
                PrismSelectItem(value: m.id, label: m.name),
            ],
            onChanged: (v) => setState(() => _author = v),
          ),
        ),
        _label(tr(context, 'When', 'Cuándo')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: PrismSelect<SchedTrigger>(
            value: _trigger,
            items: [
              for (final t in SchedTrigger.values)
                PrismSelectItem(
                  value: t,
                  label: triggerLabel(context, t),
                  leading: Icon(triggerIcon(t), size: 20),
                ),
            ],
            onChanged: (v) => setState(() => _trigger = v ?? _trigger),
          ),
        ),
        const SizedBox(height: 8),
        ..._triggerFields(members),
        if (problem != null && _text.text.trim().isNotEmpty)
          _note(problem, icon: Icons.error_outline),
        const SizedBox(height: 12),
        _note(
          tr(
            context,
            'Prism sends scheduled messages from this device while it is running. If Prism is closed at the time, the message goes out the next time it opens. Missed repeats are sent once, not once for each.',
            'Prism envía los mensajes programados desde este dispositivo mientras está abierto. Si Prism está cerrado en ese momento, el mensaje sale la próxima vez que se abra. Las repeticiones perdidas se envían una sola vez.',
          ),
          icon: Icons.phone_android_outlined,
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

// ── Management ───────────────────────────────────────────────────────────────

/// Pending, delivered, canceled and failed scheduled messages. With
/// [conversationId], only that conversation's.
class ScheduledMessagesScreen extends ConsumerStatefulWidget {
  const ScheduledMessagesScreen({super.key, this.conversationId});
  final String? conversationId;

  @override
  ConsumerState<ScheduledMessagesScreen> createState() =>
      _ScheduledMessagesScreenState();
}

class _ScheduledMessagesScreenState
    extends ConsumerState<ScheduledMessagesScreen> {
  SchedStatus _tab = SchedStatus.pending;

  String _tabLabel(SchedStatus s) => switch (s) {
    SchedStatus.pending => tr(context, 'Pending', 'Pendientes'),
    SchedStatus.delivered => tr(context, 'Delivered', 'Enviados'),
    SchedStatus.canceled => tr(context, 'Canceled', 'Cancelados'),
    SchedStatus.failed => tr(context, 'Failed', 'Fallidos'),
  };

  @override
  Widget build(BuildContext context) {
    final all = ref
        .watch(scheduledMessagesProvider)
        .where(
          (s) =>
              widget.conversationId == null ||
              s.conversationId == widget.conversationId,
        )
        .toList();
    final ctx = ref.watch(scheduleContextProvider);
    final now = DateTime.now();
    final shown = all.where((s) => s.status == _tab).toList();
    if (_tab == SchedStatus.pending) {
      // Soonest first; ones waiting on a front or a tap go last.
      shown.sort((a, b) {
        final x = nextDue(a, now, ctx), y = nextDue(b, now, ctx);
        if (x == null && y == null) return 0;
        if (x == null) return 1;
        if (y == null) return -1;
        return x.compareTo(y);
      });
    }
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'Scheduled messages', 'Mensajes programados'),
        showBackButton: true,
        trailing: widget.conversationId == null
            ? null
            : PrismIconButton(
                icon: Icons.add,
                tooltip: tr(context, 'Schedule', 'Programar'),
                onPressed: () => showScheduleEditor(
                  context,
                  conversationId: widget.conversationId!,
                  authorId: ref.read(speakingAsProvider),
                ),
              ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: PrismSegmentedControl<SchedStatus>(
              segments: [
                for (final s in SchedStatus.values)
                  PrismSegment(
                    value: s,
                    label: _tabLabel(s),
                    badgeCount: s == SchedStatus.failed
                        ? all.where((m) => m.status == s).length
                        : null,
                  ),
              ],
              selected: _tab,
              onChanged: (v) => setState(() => _tab = v),
            ),
          ),
          Expanded(
            child: shown.isEmpty
                ? EmptyState(
                    icon: const Icon(Icons.schedule_send_outlined),
                    title: switch (_tab) {
                      SchedStatus.pending => tr(
                        context,
                        'Nothing scheduled',
                        'Nada programado',
                      ),
                      _ => tr(context, 'Nothing here', 'Nada por aquí'),
                    },
                    subtitle: tr(
                      context,
                      'Schedule a message from the Tools menu in any conversation.',
                      'Programa un mensaje desde el menú Herramientas de cualquier conversación.',
                    ),
                  )
                : ListView(
                    padding: EdgeInsets.only(
                      bottom: NavBarInset.of(context) + 16,
                    ),
                    children: [
                      for (final s in shown)
                        _ScheduledRow(
                          s: s,
                          showConversation: widget.conversationId == null,
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _ScheduledRow extends ConsumerWidget {
  const _ScheduledRow({required this.s, required this.showConversation});
  final ScheduledMessage s;
  final bool showConversation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final members = ref.watch(allMembersProvider).value ?? const <Member>[];
    final names = {for (final m in members) m.id: m.name};
    final events = {
      for (final e
          in ref.watch(calendarEventsProvider).value ?? const <CalendarEvent>[])
        e.id: e.title,
    };
    final convs = ref.watch(conversationsProvider).value ?? const [];
    final conv = convs.where((c) => c.id == s.conversationId).firstOrNull;
    final es = tr(context, 'en', 'es') == 'es';
    final next = nextDue(s, DateTime.now(), ref.watch(scheduleContextProvider));
    final lines = <String>[
      scheduleSummary(context, s, names: names, events: events),
      [
        if (s.authorId != null) names[s.authorId] ?? '?',
        if (showConversation && conv != null)
          conversationLabel(conv, names, es: es),
        if (showConversation && conv == null)
          tr(context, 'Conversation not found', 'Conversación no encontrada'),
      ].join(' · '),
      if (s.status == SchedStatus.pending &&
          s.trigger.recurring &&
          next != null)
        tr(
          context,
          'Next: ${_when(context, next)}',
          'Próximo: ${_when(context, next)}',
        ),
      if (s.lastSent != null)
        tr(
          context,
          'Last sent ${_when(context, s.lastSent!)}${s.sentCount > 1 ? ' · ${s.sentCount} times' : ''}',
          'Último envío ${_when(context, s.lastSent!)}${s.sentCount > 1 ? ' · ${s.sentCount} veces' : ''}',
        ),
      if (s.status == SchedStatus.failed && s.error != null)
        tr(context, 'Error: ${s.error}', 'Error: ${s.error}'),
    ];
    return PrismListRow(
      leading: Icon(
        s.status == SchedStatus.failed
            ? Icons.error_outline
            : triggerIcon(s.trigger),
        color: s.status == SchedStatus.failed ? theme.colorScheme.error : null,
      ),
      title: Text(s.text, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(lines.where((l) => l.isNotEmpty).join('\n')),
      onTap: () => _actions(context, ref),
    );
  }

  Future<void> _actions(BuildContext context, WidgetRef ref) async {
    final a = ref.read(chatScheduleActionsProvider);
    String? choice;
    await PrismSheet.show<void>(
      context: context,
      title: tr(context, 'Scheduled message', 'Mensaje programado'),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (id, icon, en, esL) in [
            ('edit', Icons.edit_outlined, 'Edit', 'Editar'),
            ('send', Icons.send_outlined, 'Send now', 'Enviar ahora'),
            if (s.status == SchedStatus.pending)
              ('cancel', Icons.cancel_outlined, 'Cancel', 'Cancelar')
            else
              (
                'restore',
                Icons.restore,
                'Schedule again',
                'Volver a programar',
              ),
            ('dup', Icons.copy_outlined, 'Duplicate', 'Duplicar'),
            ('delete', Icons.delete_outline, 'Delete', 'Eliminar'),
          ])
            PrismListRow(
              leading: Icon(icon),
              title: Text(tr(ctx, en, esL)),
              destructive: id == 'delete',
              onTap: () {
                choice = id;
                Navigator.of(ctx).pop();
              },
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
    if (!context.mounted || choice == null) return;
    switch (choice) {
      case 'edit':
        await showScheduleEditor(
          context,
          conversationId: s.conversationId,
          existing: s,
        );
      case 'send':
        final ok = await a.deliver(s);
        if (!context.mounted) return;
        ok
            ? PrismToast.show(context, message: tr(context, 'Sent', 'Enviado'))
            : PrismToast.error(
                context,
                message: tr(context, 'Couldn’t send', 'No se pudo enviar'),
              );
      case 'cancel':
        await a.setStatus(s, SchedStatus.canceled);
      case 'restore':
        await a.setStatus(s, SchedStatus.pending);
      case 'dup':
        await a.duplicate(s);
        if (context.mounted) {
          PrismToast.show(
            context,
            message: tr(
              context,
              'Duplicated to Pending',
              'Duplicado en Pendientes',
            ),
          );
        }
      case 'delete':
        final yes = await PrismDialog.confirm(
          context: context,
          title: tr(
            context,
            'Delete this scheduled message?',
            '¿Eliminar este mensaje programado?',
          ),
          message: tr(
            context,
            'Messages it already sent stay in the conversation.',
            'Los mensajes que ya envió se quedan en la conversación.',
          ),
          confirmLabel: tr(context, 'Delete', 'Eliminar'),
          destructive: true,
        );
        if (yes) await a.delete(s);
    }
  }
}
