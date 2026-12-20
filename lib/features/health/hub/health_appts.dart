import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:share_plus/share_plus.dart';

import 'package:prism_plurality/core/features/feature_state.dart';
import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/features/contacts/providers/contact_providers.dart';
import 'package:prism_plurality/features/health/health_model.dart';
import 'package:prism_plurality/features/health/health_widgets.dart';
import 'package:prism_plurality/features/health/hub/health_handoff.dart';
import 'package:prism_plurality/features/health/hub/health_hub_data.dart';
import 'package:prism_plurality/features/health/hub/health_meds.dart' show medFormLabel;
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

String apptTypeLabel(String t, bool es, {String? custom}) => switch (t) {
  ApptType.primary => es ? 'Atención primaria' : 'Primary care',
  ApptType.dental => es ? 'Dentista' : 'Dental',
  ApptType.vision => es ? 'Vista' : 'Vision',
  ApptType.therapy => es ? 'Terapia' : 'Therapy',
  ApptType.psychiatry => es ? 'Psiquiatría' : 'Psychiatry',
  ApptType.specialist => es ? 'Especialista' : 'Specialist',
  ApptType.physio => es ? 'Fisioterapia' : 'Physical therapy',
  ApptType.lab => es ? 'Análisis' : 'Lab work',
  ApptType.imaging => es ? 'Imagen' : 'Imaging',
  ApptType.vaccination => es ? 'Vacuna' : 'Vaccination',
  ApptType.checkup => es ? 'Revisión' : 'Check-up',
  ApptType.followUp => es ? 'Seguimiento' : 'Follow-up',
  ApptType.virtual => es ? 'Telemedicina' : 'Telehealth',
  _ => (custom?.trim().isNotEmpty ?? false) ? custom! : (es ? 'Otro' : 'Other'),
};

IconData apptTypeIcon(String t) => switch (t) {
  ApptType.dental => PhosphorIcons.tooth(),
  ApptType.vision => PhosphorIcons.eye(),
  ApptType.therapy => PhosphorIcons.chatsCircle(),
  ApptType.psychiatry => PhosphorIcons.brain(),
  ApptType.specialist => PhosphorIcons.stethoscope(),
  ApptType.physio => PhosphorIcons.personSimpleWalk(),
  ApptType.lab => PhosphorIcons.testTube(),
  ApptType.imaging => PhosphorIcons.scan(),
  ApptType.vaccination => PhosphorIcons.syringe(),
  ApptType.virtual => PhosphorIcons.videoCamera(),
  ApptType.followUp => PhosphorIcons.arrowsClockwise(),
  _ => PhosphorIcons.firstAid(),
};

String apptStatusLabel(String s, bool es) => switch (s) {
  ApptStatus.scheduled => es ? 'Programada' : 'Scheduled',
  ApptStatus.confirmed => es ? 'Confirmada' : 'Confirmed',
  ApptStatus.completed => es ? 'Realizada' : 'Completed',
  ApptStatus.rescheduled => es ? 'Reprogramada' : 'Rescheduled',
  ApptStatus.cancelled => es ? 'Cancelada' : 'Cancelled',
  ApptStatus.awaitingFollowUp => es ? 'Pendiente de seguimiento' : 'Awaiting follow-up',
  _ => s,
};

bool _same(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

// ───────────────────────────── Itinerary ─────────────────────────────

/// The Appointments section: an itinerary of what's coming, past visits
/// waiting for notes, and providers (linked to Contacts).
class HealthApptsPage extends ConsumerWidget {
  const HealthApptsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final all = ref.watch(appointmentsProvider);
    final now = DateTime.now();
    final upcoming = [for (final a in all) if (a.isUpcoming) a]..sort((a, b) => a.start.compareTo(b.start));
    final past = [for (final a in all) if (!a.isUpcoming) a]..sort((a, b) => b.start.compareTo(a.start));
    final byDay = <DateTime, List<Appointment>>{};
    for (final a in upcoming) {
      byDay.putIfAbsent(DateTime(a.start.year, a.start.month, a.start.day), () => []).add(a);
    }
    final providers = <String, Appointment>{};
    for (final a in all) {
      final p = a.provider?.trim();
      if (p != null && p.isNotEmpty) providers.putIfAbsent(p.toLowerCase(), () => a);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: PrismButton(label: es ? 'Nueva cita' : 'New appointment', icon: PhosphorIcons.plus(), tone: PrismButtonTone.filled, onPressed: () => showApptEditor(context))),
            const SizedBox(width: 8),
            PrismButton(label: es ? 'Calendario' : 'Calendar', icon: PhosphorIcons.calendarBlank(), onPressed: () => context.push(AppRoutePaths.calendar)),
          ],
        ),
        const SizedBox(height: 12),
        if (upcoming.isEmpty)
          HubCard(child: Text(es ? 'No hay citas próximas.' : 'No upcoming appointments.', style: theme.textTheme.bodyMedium)),
        for (final e in byDay.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
            child: Text('${dayHeading(context, e.key)} · ${_rel(e.key, now, es)}', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          ),
          for (final a in e.value) Padding(padding: const EdgeInsets.only(bottom: 8), child: ApptTile(appt: a)),
        ],
        if (past.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
            child: Text(es ? 'Anteriores' : 'Past', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          ),
          for (final a in past.take(20)) Padding(padding: const EdgeInsets.only(bottom: 8), child: ApptTile(appt: a)),
        ],
        const SizedBox(height: 8),
        HubCard(
          title: es ? 'Profesionales' : 'Providers',
          icon: PhosphorIcons.addressBook(),
          onOpen: () => context.push(AppRoutePaths.contacts),
          openLabel: es ? 'Contactos' : 'Contacts',
          child: providers.isEmpty
              ? Text(
                  es ? 'Los profesionales de tus citas aparecen aquí. Guarda sus datos en Contactos.' : 'Providers from your appointments appear here. Keep their details in Contacts.',
                  style: theme.textTheme.bodySmall,
                )
              : Column(
                  children: [
                    for (final a in providers.values)
                      PrismListRow(
                        dense: true,
                        leading: HubIconBadge(apptTypeIcon(a.type), size: 36),
                        title: Text(a.provider!),
                        subtitle: Text([?a.specialty, ?a.facility].join(' · ')),
                        showChevron: true,
                        onTap: () => a.providerContact != null ? context.push(AppRoutePaths.contact(a.providerContact!)) : context.push(AppRoutePaths.contacts),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

String _rel(DateTime d, DateTime now, bool es) {
  final days = DateTime(d.year, d.month, d.day).difference(DateTime(now.year, now.month, now.day)).inDays;
  if (days == 0) return es ? 'hoy' : 'today';
  if (days == 1) return es ? 'mañana' : 'tomorrow';
  if (days < 0) return es ? 'hace ${-days} días' : '${-days} days ago';
  return es ? 'en $days días' : 'in $days days';
}

class ApptTile extends StatelessWidget {
  const ApptTile({super.key, required this.appt});
  final Appointment appt;

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final a = appt;
    final check = a.checklist;
    final needsNotes = a.status == ApptStatus.completed && (a.visitNotes == null && a.instructions == null) || (!a.isUpcoming && a.status != ApptStatus.cancelled && a.status != ApptStatus.completed);
    return HubInset(
      onTap: () => showApptDetail(context, a.id),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 58,
            child: Column(
              children: [
                Text(DateFormat.jm(context.dateLocale).format(a.start), style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800)),
                Text('${a.durationMin} min', style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
              ],
            ),
          ),
          Container(width: 2, height: 56, color: cs.primary.withValues(alpha: 0.4), margin: const EdgeInsets.symmetric(horizontal: 8)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(apptTypeIcon(a.type), size: 16, color: cs.primary),
                    const SizedBox(width: 6),
                    Expanded(child: Text(a.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
                  ],
                ),
                if (a.provider != null) Text(a.provider!, style: theme.textTheme.bodySmall),
                if ((a.facility ?? a.address ?? a.link) != null)
                  Text((a.facility ?? a.address ?? a.link)!, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    HubPill(apptStatusLabel(a.status, es)),
                    if (!a.isUpcoming) HubPill(DateFormat.yMMMd(context.dateLocale).format(a.start)),
                    if (check.isNotEmpty) HubPill('${check.where((c) => c.done).length}/${check.length} ${es ? 'listo' : 'ready'}', icon: PhosphorIcons.checkSquare()),
                    if (needsNotes) HubPill(es ? 'Añadir notas' : 'Add notes', icon: PhosphorIcons.notePencil()),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────── Detail ─────────────────────────────

Future<void> showApptDetail(BuildContext context, String id, {int tab = 0}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _ApptDetail(id: id, scroll: scroll, initialTab: tab),
);

class _ApptDetail extends ConsumerStatefulWidget {
  const _ApptDetail({required this.id, required this.scroll, this.initialTab = 0});
  final String id;
  final ScrollController scroll;
  final int initialTab;
  @override
  ConsumerState<_ApptDetail> createState() => _ApptDetailState();
}

class _ApptDetailState extends ConsumerState<_ApptDetail> {
  late int _tab = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final a = ref.watch(appointmentsProvider).where((x) => x.id == widget.id).firstOrNull;
    if (a == null) return Center(child: Text(es ? 'Esta cita ya no existe.' : 'This appointment no longer exists.'));
    final act = ref.read(healthHubActionsProvider);
    final tabs = [es ? 'Detalles' : 'Details', es ? 'Preparar' : 'Prepare', es ? 'Después' : 'After visit'];
    return SafeArea(
      child: ListView(
        controller: widget.scroll,
        padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.viewInsetsOf(context).bottom),
        children: [
          Row(
            children: [
              HubIconBadge(apptTypeIcon(a.type), size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.title, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                    Text('${DateFormat.yMMMEd(context.dateLocale).add_jm().format(a.start)} · ${apptTypeLabel(a.type, es, custom: a.customType)}', style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              IconButton(tooltip: es ? 'Editar' : 'Edit', icon: Icon(PhosphorIcons.pencilSimple()), onPressed: () => showApptEditor(context, existing: a)),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in ApptStatus.values)
                PrismChip(label: apptStatusLabel(s, es), selected: a.status == s, onTap: () => act.patch(a.record, {'status': s})),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            height: 44,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: cs.surfaceContainer, borderRadius: BorderRadius.circular(22)),
            child: Row(
              children: [
                for (final (i, t) in tabs.indexed)
                  Expanded(
                    child: Semantics(
                      selected: _tab == i,
                      button: true,
                      child: Material(
                        color: _tab == i ? cs.primary : Colors.transparent,
                        borderRadius: BorderRadius.circular(18),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => setState(() => _tab = i),
                          child: Center(child: Text(t, style: theme.textTheme.labelLarge?.copyWith(color: _tab == i ? cs.onPrimary : null))),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionSwitcher(
 id: _tab,
 child: switch (_tab) {
            0 => _DetailsTab(appt: a),
            1 => _PrepareTab(appt: a),
            _ => _AfterTab(appt: a),
          },
),
        ],
      ),
    );
  }
}

class _InfoRows extends StatelessWidget {
  const _InfoRows(this.rows);
  final List<(IconData, String, String?)> rows;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shown = [for (final r in rows) if (r.$3 != null && r.$3!.trim().isNotEmpty) r];
    if (shown.isEmpty) return const SizedBox.shrink();
    return HubCard(
      child: Column(
        children: [
          for (final r in shown)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(r.$1, size: 18, color: theme.colorScheme.primary),
                  const SizedBox(width: 10),
                  SizedBox(width: 110, child: Text(r.$2, style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant))),
                  Expanded(child: SelectableText(r.$3!, style: theme.textTheme.bodyMedium)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _DetailsTab extends ConsumerWidget {
  const _DetailsTab({required this.appt});
  final Appointment appt;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = healthEs(context);
    final a = appt;
    final ep = a.episodeId == null ? null : (ref.watch(visibleHealthRecordsProvider).value ?? const []).where((r) => r.id == a.episodeId).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _InfoRows([
          (PhosphorIcons.userCircle(), es ? 'Profesional' : 'Provider', a.provider),
          (PhosphorIcons.stethoscope(), es ? 'Especialidad' : 'Specialty', a.specialty),
          (PhosphorIcons.buildings(), es ? 'Centro' : 'Facility', a.facility),
          (PhosphorIcons.mapPin(), es ? 'Dirección' : 'Address', a.address),
          (PhosphorIcons.link(), es ? 'Enlace' : 'Link', a.link),
          (PhosphorIcons.phone(), es ? 'Contacto' : 'Contact', a.contact),
          (PhosphorIcons.clock(), es ? 'Duración' : 'Duration', '${a.durationMin} min'),
          (PhosphorIcons.chatText(), es ? 'Motivo' : 'Reason', a.reason),
          (PhosphorIcons.handHeart(), es ? 'Apoyo' : 'Support person', a.support),
          (PhosphorIcons.car(), es ? 'Transporte' : 'Transport', a.transport),
          (PhosphorIcons.folders(), es ? 'Episodio' : 'Episode', ep?.title),
          (PhosphorIcons.bell(), es ? 'Recordatorios' : 'Reminders', a.remindMinutes.map((m) => _remindLabel(m, es)).join(', ')),
        ]),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (a.providerContact != null)
              PrismButton(label: es ? 'Abrir contacto' : 'Open contact', icon: PhosphorIcons.addressBook(), onPressed: () => context.push(AppRoutePaths.contact(a.providerContact!))),
            PrismButton(label: es ? 'Ver en el calendario' : 'View in Calendar', icon: PhosphorIcons.calendarBlank(), onPressed: () => context.push(AppRoutePaths.calendar)),
            PrismButton(
              label: es ? 'Eliminar' : 'Delete',
              icon: PhosphorIcons.trash(),
              tone: PrismButtonTone.destructive,
              onPressed: () async {
                final ok = await PrismDialog.confirm(
                  context: context,
                  title: es ? '¿Eliminar esta cita?' : 'Delete this appointment?',
                  confirmLabel: es ? 'Eliminar' : 'Delete',
                  cancelLabel: es ? 'Cancelar' : 'Cancel',
                  destructive: true,
                );
                if (!ok) return;
                await ref.read(healthHubActionsProvider).deleteRecord(a.record);
                if (context.mounted) Navigator.of(context).pop();
              },
            ),
          ],
        ),
      ],
    );
  }
}

String _remindLabel(int m, bool es) => m >= 1440
    ? (es ? '${m ~/ 1440} d antes' : '${m ~/ 1440}d before')
    : m >= 60
    ? (es ? '${m ~/ 60} h antes' : '${m ~/ 60}h before')
    : (es ? '$m min antes' : '$m min before');

/// An editable list of short lines (questions, things to bring...).
class _LineList extends StatefulWidget {
  const _LineList({required this.title, required this.icon, required this.items, required this.onChanged, this.hint});
  final String title;
  final IconData icon;
  final List<String> items;
  final ValueChanged<List<String>> onChanged;
  final String? hint;
  @override
  State<_LineList> createState() => _LineListState();
}

class _LineListState extends State<_LineList> {
  final _c = TextEditingController();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _add() {
    final t = _c.text.trim();
    if (t.isEmpty) return;
    widget.onChanged([...widget.items, t]);
    _c.clear();
  }

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: HubCard(
        title: widget.title,
        icon: widget.icon,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, s) in widget.items.indexed)
              Row(
                children: [
                  const Text('•  '),
                  Expanded(child: Text(s)),
                  IconButton(tooltip: es ? 'Quitar' : 'Remove', icon: Icon(PhosphorIcons.x(), size: 16), onPressed: () => widget.onChanged([...widget.items]..removeAt(i))),
                ],
              ),
            Row(
              children: [
                Expanded(child: PrismTextField(controller: _c, hintText: widget.hint ?? (es ? 'Añadir…' : 'Add…'), textCapitalization: TextCapitalization.sentences, onSubmitted: (_) => _add())),
                IconButton(tooltip: es ? 'Añadir' : 'Add', icon: Icon(PhosphorIcons.plus()), onPressed: _add),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A multi-line note that saves when it loses focus.
class _NoteField extends StatefulWidget {
  const _NoteField({required this.label, required this.value, required this.onSave, this.hint});
  final String label;
  final String? value;
  final ValueChanged<String?> onSave;
  final String? hint;
  @override
  State<_NoteField> createState() => _NoteFieldState();
}

class _NoteFieldState extends State<_NoteField> {
  late final _c = TextEditingController(text: widget.value ?? '');
  final _f = FocusNode();

  @override
  void initState() {
    super.initState();
    _f.addListener(() {
      if (!_f.hasFocus) _commit();
    });
  }

  void _commit() {
    final t = _c.text.trim();
    if (t != (widget.value ?? '')) widget.onSave(t.isEmpty ? null : t);
  }

  @override
  void dispose() {
    _commit();
    _c.dispose();
    _f.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      HealthFormLabel(widget.label, optional: true, top: 10),
      PrismTextField(controller: _c, focusNode: _f, hintText: widget.hint, minLines: 2, maxLines: 6, textCapitalization: TextCapitalization.sentences),
    ],
  );
}

/// Preparation workspace: questions, things to discuss and bring, a
/// checklist, access and communication needs, and a shareable summary.
class _PrepareTab extends ConsumerWidget {
  const _PrepareTab({required this.appt});
  final Appointment appt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = healthEs(context);
    final a = appt;
    final act = ref.read(healthHubActionsProvider);
    void set(String k, Object? v) => act.patch(a.record, {k: v});
    final check = a.checklist;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _LineList(title: es ? 'Preguntas' : 'Questions to ask', icon: PhosphorIcons.question(), items: a.questions, onChanged: (v) => set('questions', v)),
        _LineList(title: es ? 'Para hablar' : 'Things to discuss', icon: PhosphorIcons.chatsCircle(), items: a.toDiscuss, onChanged: (v) => set('discuss', v)),
        _LineList(title: es ? 'Llevar' : 'Bring with you', icon: PhosphorIcons.backpack(), items: a.bring, hint: es ? 'p. ej. tarjeta sanitaria' : 'e.g. insurance card', onChanged: (v) => set('bring', v)),
        HubCard(
          title: es ? 'Lista' : 'Checklist',
          icon: PhosphorIcons.checkSquare(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, c) in check.indexed)
                Row(
                  children: [
                    Checkbox(
                      value: c.done,
                      onChanged: (v) => set('checklist', [for (final (j, x) in check.indexed) {'t': x.text, 'd': j == i ? v == true : x.done}]),
                    ),
                    Expanded(child: Text(c.text, style: TextStyle(decoration: c.done ? TextDecoration.lineThrough : null))),
                    IconButton(tooltip: es ? 'Quitar' : 'Remove', icon: Icon(PhosphorIcons.x(), size: 16), onPressed: () => set('checklist', [for (final (j, x) in check.indexed) if (j != i) {'t': x.text, 'd': x.done}])),
                  ],
                ),
              HubDashedButton(
                label: es ? 'Añadir paso' : 'Add step',
                icon: PhosphorIcons.plus(),
                onTap: () async {
                  final t = await _ask(context, es ? 'Nuevo paso' : 'New step');
                  if (t != null) set('checklist', [for (final x in check) {'t': x.text, 'd': x.done}, {'t': t, 'd': false}]);
                },
              ),
            ],
          ),
        ),
        _NoteField(label: es ? 'Inquietudes' : 'Concerns', value: a.concerns, onSave: (v) => set('concerns', v)),
        _NoteField(label: es ? 'Accesibilidad' : 'Accessibility needs', value: a.accessibility, onSave: (v) => set('access', v)),
        _NoteField(label: es ? 'Comunicación' : 'Communication needs', value: a.communication, onSave: (v) => set('comms', v)),
        _NoteField(label: es ? 'Sensorial' : 'Sensory needs', value: a.sensory, onSave: (v) => set('sensory', v)),
        _NoteField(
          label: es ? 'Notas del sistema' : 'Plural / system notes',
          value: a.pluralNotes,
          hint: es ? 'p. ej. quién suele estar al frente en citas' : 'e.g. who usually fronts for appointments',
          onSave: (v) => set('plural', v),
        ),
        const SizedBox(height: 14),
        PrismButton(
          label: es ? 'Crear resumen para la visita' : 'Create visit summary',
          icon: PhosphorIcons.fileText(),
          tone: PrismButtonTone.filled,
          expanded: true,
          onPressed: () => _summary(context, ref, a),
        ),
      ],
    );
  }

  Future<void> _summary(BuildContext context, WidgetRef ref, Appointment a) async {
    final es = healthEs(context);
    final parts = <String, String>{
      'symptoms': es ? 'Síntomas recientes (30 días)' : 'Recent symptoms (30 days)',
      'meds': es ? 'Medicamentos actuales' : 'Current medications',
      'conditions': es ? 'Condiciones' : 'Conditions',
      'questions': es ? 'Preguntas y temas' : 'Questions and topics',
      'needs': es ? 'Necesidades' : 'Needs',
    };
    final chosen = {...(a.summaryParts.isEmpty ? parts.keys : a.summaryParts)};
    final ok = await PrismSheet.show<bool>(
      context: context,
      title: es ? 'Qué incluir' : 'What to include',
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final e in parts.entries)
                Row(children: [
                  Checkbox(value: chosen.contains(e.key), onChanged: (v) => setS(() => v == true ? chosen.add(e.key) : chosen.remove(e.key))),
                  Expanded(child: Text(e.value)),
                ]),
              const SizedBox(height: 10),
              PrismButton(label: es ? 'Compartir' : 'Share', icon: PhosphorIcons.shareNetwork(), tone: PrismButtonTone.filled, expanded: true, onPressed: () => Navigator.of(ctx).pop(true)),
            ],
          ),
        ),
      ),
    );
    if (ok != true) return;
    await ref.read(healthHubActionsProvider).patch(a.record, {'summary': chosen.toList()});
    final text = buildVisitSummary(
      appt: a,
      parts: chosen,
      checkins: [for (final r in ref.read(visibleHealthRecordsProvider).value ?? const []) if (r.kind == 'health.checkin') r],
      meds: [for (final m in ref.read(medicationsProvider)) if (!m.archived) m],
      conditions: ref.read(healthConditionsProvider),
      es: es,
    );
    await SharePlus.instance.share(ShareParams(text: text, subject: a.title));
  }
}

/// Plain text a person can show or send to a clinician. Only what was
/// chosen, and only records the current alter may see.
String buildVisitSummary({
  required Appointment appt,
  required Set<String> parts,
  required List<dynamic> checkins,
  required List<Medication> meds,
  required List<HealthCondition> conditions,
  required bool es,
  DateTime? now,
}) {
  final b = StringBuffer();
  final at = now ?? DateTime.now();
  b.writeln(appt.title);
  b.writeln(DateFormat.yMMMEd().add_jm().format(appt.start));
  if (appt.reason != null) b.writeln('${es ? 'Motivo' : 'Reason'}: ${appt.reason}');
  if (parts.contains('symptoms')) {
    b.writeln();
    b.writeln(es ? 'SÍNTOMAS RECIENTES' : 'RECENT SYMPTOMS');
    for (final c in checkins) {
      final when = c.happenedAt as DateTime;
      if (at.difference(when).inDays > 30) continue;
      for (final s in c.symptoms as List<HealthSymptom>) {
        b.writeln('- ${DateFormat.MMMd().format(when)}: ${s.label}${s.severity == null ? '' : ' (${severityLabel(s.severity!, es)})'}');
      }
    }
  }
  if (parts.contains('meds') && meds.isNotEmpty) {
    b.writeln();
    b.writeln(es ? 'MEDICAMENTOS' : 'MEDICATIONS');
    for (final m in meds) {
      b.writeln('- ${m.name}${m.strength == null ? '' : ' ${m.strength}'} · ${medFormLabel(m.form, es)}${m.instructions == null ? '' : ' · ${m.instructions}'}');
    }
  }
  if (parts.contains('conditions') && conditions.isNotEmpty) {
    b.writeln();
    b.writeln(es ? 'CONDICIONES' : 'CONDITIONS');
    for (final c in conditions) {
      b.writeln('- ${c.name} (${c.diagnosed ? (es ? 'diagnosticada' : 'diagnosed') : (es ? 'observada' : 'observed')})');
    }
  }
  if (parts.contains('questions') && (appt.questions.isNotEmpty || appt.toDiscuss.isNotEmpty)) {
    b.writeln();
    b.writeln(es ? 'PREGUNTAS Y TEMAS' : 'QUESTIONS AND TOPICS');
    for (final q in [...appt.questions, ...appt.toDiscuss]) {
      b.writeln('- $q');
    }
  }
  if (parts.contains('needs')) {
    final needs = [?appt.accessibility, ?appt.communication, ?appt.sensory];
    if (needs.isNotEmpty) {
      b.writeln();
      b.writeln(es ? 'NECESIDADES' : 'NEEDS');
      for (final n in needs) {
        b.writeln('- $n');
      }
    }
  }
  return b.toString().trimRight();
}

/// After-visit workspace.
class _AfterTab extends ConsumerWidget {
  const _AfterTab({required this.appt});
  final Appointment appt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = healthEs(context);
    final a = appt;
    final act = ref.read(healthHubActionsProvider);
    void set(String k, Object? v) => act.patch(a.record, {k: v});
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (a.status != ApptStatus.completed)
          PrismButton(label: es ? 'Marcar como realizada' : 'Mark as completed', icon: PhosphorIcons.checkCircle(), onPressed: () => set('status', ApptStatus.completed)),
        _NoteField(label: es ? 'Notas de la visita' : 'Visit notes', value: a.visitNotes, onSave: (v) => set('visitNotes', v)),
        _NoteField(label: es ? 'Profesional que atendió' : 'Clinician seen', value: a.clinicianInfo, onSave: (v) => set('clinician', v)),
        _NoteField(label: es ? 'Qué se habló' : 'What was discussed', value: a.discussed, onSave: (v) => set('discussed', v)),
        _NoteField(label: es ? 'Indicaciones' : 'Instructions given', value: a.instructions, onSave: (v) => set('instructions', v)),
        _NoteField(label: es ? 'Cambios de medicación' : 'Medication changes', value: a.medChanges, hint: es ? 'Tal como te lo indicaron' : 'As your clinician told you', onSave: (v) => set('medChanges', v)),
        _NoteField(label: es ? 'Pruebas' : 'Tests ordered', value: a.tests, onSave: (v) => set('tests', v)),
        _NoteField(label: es ? 'Derivaciones' : 'Referrals', value: a.referrals, onSave: (v) => set('referrals', v)),
        _NoteField(label: es ? 'Seguimiento' : 'Follow-up', value: a.followUp, onSave: (v) => set('followUp', v)),
        _NoteField(label: es ? 'Reflexiones' : 'Reflections', value: a.reflections, hint: es ? 'Cómo fue para ti / el sistema' : 'How it went for you / the system', onSave: (v) => set('reflections', v)),
        const SizedBox(height: 12),
        if (a.hasAfterVisit) ...[
          PrismButton(
            label: es ? 'Resumen para otros headmates' : 'Catch-up for other headmates',
            icon: PhosphorIcons.handshake(),
            onPressed: () => showVisitHandoff(context, a.id),
          ),
          const SizedBox(height: 8),
        ],
        PrismButton(
          label: es ? 'Programar seguimiento' : 'Book a follow-up',
          icon: PhosphorIcons.calendarPlus(),
          onPressed: () => showApptEditor(context, followUpOf: a),
        ),
      ],
    );
  }
}

Future<String?> _ask(BuildContext context, String title) {
  final c = TextEditingController();
  final es = healthEs(context);
  return PrismSheet.show<String>(
    context: context,
    title: title,
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PrismTextField(controller: c, autofocus: true, textCapitalization: TextCapitalization.sentences, onSubmitted: (v) => Navigator.of(ctx).pop(v.trim().isEmpty ? null : v.trim())),
          const SizedBox(height: 12),
          PrismButton(label: es ? 'Añadir' : 'Add', tone: PrismButtonTone.filled, expanded: true, onPressed: () => Navigator.of(ctx).pop(c.text.trim().isEmpty ? null : c.text.trim())),
        ],
      ),
    ),
  );
}

// ───────────────────────────── Editor ─────────────────────────────

Future<void> showApptEditor(BuildContext context, {Appointment? existing, Appointment? followUpOf}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _ApptEditor(scroll: scroll, existing: existing, followUpOf: followUpOf),
);

class _ApptEditor extends ConsumerStatefulWidget {
  const _ApptEditor({required this.scroll, this.existing, this.followUpOf});
  final ScrollController scroll;
  final Appointment? existing;
  final Appointment? followUpOf;
  @override
  ConsumerState<_ApptEditor> createState() => _ApptEditorState();
}

class _ApptEditorState extends ConsumerState<_ApptEditor> {
  Appointment? get _e => widget.existing;
  Appointment? get _seed => widget.existing ?? widget.followUpOf;
  late final _title = TextEditingController(text: _e?.title ?? (widget.followUpOf == null ? '' : '${widget.followUpOf!.title} – follow-up'));
  late final _customType = TextEditingController(text: _seed?.customType ?? '');
  late final _provider = TextEditingController(text: _seed?.provider ?? '');
  late final _specialty = TextEditingController(text: _seed?.specialty ?? '');
  late final _facility = TextEditingController(text: _seed?.facility ?? '');
  late final _address = TextEditingController(text: _seed?.address ?? '');
  late final _link = TextEditingController(text: _e?.link ?? '');
  late final _contact = TextEditingController(text: _seed?.contact ?? '');
  late final _reason = TextEditingController(text: _e?.reason ?? '');
  late final _support = TextEditingController(text: _e?.support ?? '');
  late final _transport = TextEditingController(text: _e?.transport ?? '');
  late String _type = widget.followUpOf != null ? ApptType.followUp : (_e?.type ?? ApptType.primary);
  late String _status = _e?.status ?? ApptStatus.scheduled;
  late DateTime _start = _e?.start ?? DateTime.now().add(const Duration(days: 1)).copyWith(hour: 10, minute: 0, second: 0, millisecond: 0, microsecond: 0);
  late int _duration = _e?.durationMin ?? 30;
  late Set<int> _remind = {...(_e?.remindMinutes ?? const [1440, 60])};
  late String? _contactId = _seed?.providerContact;
  late String? _episode = _e?.episodeId ?? widget.followUpOf?.episodeId;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_title, _customType, _provider, _specialty, _facility, _address, _link, _contact, _reason, _support, _transport]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _t(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    if (_saving || _title.text.trim().isEmpty) return;
    setState(() => _saving = true);
    await ref.read(healthHubActionsProvider).saveAppointment(
      editing: _e?.record,
      title: _title.text,
      start: _start,
      fields: {
        'type': _type,
        'customType': _type == ApptType.custom ? _t(_customType) : null,
        'provider': _t(_provider),
        'contactId': _contactId,
        'specialty': _t(_specialty),
        'facility': _t(_facility),
        'duration': _duration,
        'address': _t(_address),
        'link': _t(_link),
        'contact': _t(_contact),
        'reason': _t(_reason),
        'support': _t(_support),
        'transport': _t(_transport),
        'status': _status,
        'remind': (_remind.toList()..sort((a, b) => b.compareTo(a))),
        'episodeId': _episode,
        'tz': DateTime.now().timeZoneName,
      },
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final contacts = ref.watch(contactsProvider).value ?? const [];
    final episodes = [for (final r in ref.watch(visibleHealthRecordsProvider).value ?? const []) if (r.kind == 'health.episode' && r.episodeActive) r];
    Widget field(String label, TextEditingController c, {String? hint, int lines = 1, TextInputType? kb, bool optional = true}) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HealthFormLabel(label, optional: optional),
        PrismTextField(controller: c, hintText: hint, minLines: 1, maxLines: lines, keyboardType: kb, textCapitalization: TextCapitalization.sentences, onChanged: (_) => setState(() {})),
      ],
    );
    return SafeArea(
      child: Column(
        children: [
          HealthSheetBar(title: _e == null ? (es ? 'Nueva cita' : 'New appointment') : (es ? 'Editar cita' : 'Edit appointment'), canSave: _title.text.trim().isNotEmpty && !_saving, onSave: _save),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  controller: widget.scroll,
                  padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 32),
                  children: [
                    field(es ? 'Título' : 'Title', _title, hint: es ? 'p. ej. Revisión general' : 'e.g. Primary care check-up', optional: false),
                    HealthFormLabel(es ? 'Tipo' : 'Type'),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final t in ApptType.values)
                          PrismChip(label: apptTypeLabel(t, es), avatar: Icon(apptTypeIcon(t), size: 14), selected: _type == t, onTap: () => setState(() => _type = t)),
                      ],
                    ),
                    if (_type == ApptType.custom) field(es ? 'Nombre del tipo' : 'Type name', _customType),
                    HealthFormLabel(es ? 'Cuándo' : 'When'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        PrismButton(
                          label: DateFormat.yMMMEd(context.dateLocale).format(_start),
                          icon: PhosphorIcons.calendarBlank(),
                          onPressed: () async {
                            final d = await showPrismDatePicker(context: context, initialDate: _start, firstDate: DateTime(2000));
                            if (d != null) setState(() => _start = DateTime(d.year, d.month, d.day, _start.hour, _start.minute));
                          },
                        ),
                        PrismButton(
                          label: DateFormat.jm(context.dateLocale).format(_start),
                          icon: PhosphorIcons.clock(),
                          onPressed: () async {
                            final t = await showPrismTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_start));
                            if (t != null) setState(() => _start = DateTime(_start.year, _start.month, _start.day, t.hour, t.minute));
                          },
                        ),
                      ],
                    ),
                    HealthFormLabel(es ? 'Duración' : 'Duration'),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final m in [15, 30, 45, 60, 90, 120])
                          PrismChip(label: '$m min', selected: _duration == m, onTap: () => setState(() => _duration = m)),
                      ],
                    ),
                    field(es ? 'Profesional' : 'Provider', _provider, hint: es ? 'p. ej. Dra. López' : 'e.g. Dr. Rivera'),
                    if (contacts.isNotEmpty) ...[
                      HealthFormLabel(es ? 'Vincular a un contacto' : 'Link to a contact', optional: true),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final c in contacts.take(24))
                            PrismChip(
                              label: c.displayName,
                              selected: _contactId == c.id,
                              onTap: () => setState(() {
                                _contactId = _contactId == c.id ? null : c.id;
                                if (_contactId != null && _provider.text.trim().isEmpty) _provider.text = c.displayName;
                                if (_contactId != null && _contact.text.trim().isEmpty && c.phones.isNotEmpty) _contact.text = c.phones.first;
                              }),
                            ),
                        ],
                      ),
                    ],
                    field(es ? 'Especialidad' : 'Specialty', _specialty),
                    field(es ? 'Centro' : 'Facility', _facility),
                    field(es ? 'Dirección' : 'Address', _address, lines: 2),
                    if (_type == ApptType.virtual) field(es ? 'Enlace de la videollamada' : 'Video link', _link, kb: TextInputType.url),
                    field(es ? 'Teléfono o contacto' : 'Phone or contact', _contact, kb: TextInputType.phone),
                    field(es ? 'Motivo' : 'Reason for visit', _reason, lines: 3),
                    field(es ? 'Persona de apoyo' : 'Support person', _support),
                    field(es ? 'Transporte' : 'Transport', _transport),
                    if (episodes.isNotEmpty) ...[
                      HealthFormLabel(es ? 'Episodio' : 'Related episode', optional: true),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final e in episodes)
                            PrismChip(label: e.title, selected: _episode == e.id, onTap: () => setState(() => _episode = _episode == e.id ? null : e.id)),
                        ],
                      ),
                    ],
                    HealthFormLabel(es ? 'Recordatorios' : 'Reminders'),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final m in [10080, 2880, 1440, 120, 60, 30])
                          PrismChip(label: _remindLabel(m, es), selected: _remind.contains(m), onTap: () => setState(() => _remind.contains(m) ? _remind.remove(m) : _remind.add(m))),
                      ],
                    ),
                    HealthFormLabel(es ? 'Estado' : 'Status'),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final s in ApptStatus.values) PrismChip(label: apptStatusLabel(s, es), selected: _status == s, onTap: () => setState(() => _status = s)),
                      ],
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

// ───────────────────────────── Calendar ─────────────────────────────

/// Health appointments on [day] in the Calendar day view. Read straight
/// from Health (no calendar copies), so nothing is ever duplicated. With
/// the Health lock on, titles are hidden.
class CalendarHealthForDay extends ConsumerWidget {
  const CalendarHealthForDay({super.key, required this.day});
  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(featureEnabledProvider('health'))) return const SizedBox.shrink();
    final s = ref.watch(healthSettingsProvider);
    if (!s.calendar) return const SizedBox.shrink();
    final list = [for (final a in ref.watch(appointmentsProvider)) if (_same(a.start, day) && a.status != ApptStatus.cancelled) a]..sort((a, b) => a.start.compareTo(b.start));
    if (list.isEmpty) return const SizedBox.shrink();
    final es = healthEs(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(es ? 'Citas de salud' : 'Health appointments', style: theme.textTheme.labelLarge),
          for (final a in list)
            InkWell(
              onTap: () => context.push('${AppRoutePaths.health}?tab=appts'),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Icon(apptTypeIcon(a.type), size: 16, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    Expanded(child: Text(s.lock ? (es ? 'Cita' : 'Appointment') : a.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
                    Text(DateFormat.jm(context.dateLocale).format(a.start), style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
