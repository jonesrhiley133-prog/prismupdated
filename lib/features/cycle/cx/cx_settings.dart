// Cycle Settings: terminology, phases, calendar, logging categories,
// symptoms, predictions, Overview sections, headmates, reminders, privacy
// and data. Every change is saved straight away.
import 'package:prism_plurality/shared/widgets/prism_reveal.dart';
import 'package:go_router/go_router.dart';

import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/cycle/cx/cx_calendar.dart';
import 'package:prism_plurality/features/cycle/cx/cx_catalog.dart';
import 'package:prism_plurality/features/cycle/cx/cx_data.dart';
import 'package:prism_plurality/features/cycle/cx/cx_notifications.dart';
import 'package:prism_plurality/features/cycle/cx/cx_overview.dart';
import 'package:prism_plurality/features/cycle/cx/cx_widgets.dart';
import 'package:prism_plurality/features/cycle/utils/cycle_advanced.dart';
import 'package:prism_plurality/features/cycle/views/cycle_shared.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

class CxSettingsTab extends ConsumerWidget {
  const CxSettingsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final s = ref.watch(cxSettingsProvider);
    final a = ref.read(cxActionsProvider);
    final lang = cxLang(context);
    final phases = ref.watch(cxPhasesProvider(lang));
    final per = cxPeriodWord(context, s);
    final cyc = cxCycleWord(context, s);
    void save(Map<String, Object?> m) => a.saveSettings(m);

    Future<void> term(String key, String label, String fallback) async {
      final v = await cxAsk(context, label, initial: s.terms[key] ?? '');
      if (v == null) return;
      save({
        'terms': {...s.terms, key: v.trim()}..removeWhere((_, x) => x.isEmpty),
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Group(
          title: tr(context, 'Words', 'Palabras'),
          icon: Icons.translate,
          children: [
            PrismListRow(
              title: Text(tr(context, 'Word for “period”', 'Palabra para «periodo»')),
              trailing: Text(per),
              onTap: () =>
                  term('period', tr(context, 'Word for “period”', 'Palabra para «periodo»'), 'period'),
            ),
            PrismListRow(
              title: Text(tr(context, 'Word for “cycle”', 'Palabra para «ciclo»')),
              trailing: Text(cyc),
              onTap: () => term('cycle', tr(context, 'Word for “cycle”', 'Palabra para «ciclo»'), 'cycle'),
            ),
            PrismListRow(
              title: Text(tr(context, 'Word for “menstruation”', 'Palabra para «menstruación»')),
              trailing: Text(s.menstruationWord(tr(context, 'menstruation', 'menstruación'))),
              onTap: () => term(
                'menstruation',
                tr(context, 'Word for “menstruation”', 'Palabra para «menstruación»'),
                '',
              ),
            ),
          ],
        ),
        _Group(
          title: tr(context, 'Phases', 'Fases'),
          icon: Icons.donut_large_outlined,
          children: [
            for (final p in phases)
              PrismListRow(
                leading: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(color: cxPhaseColor(context, p, s), shape: BoxShape.circle),
                ),
                title: Text(p.name),
                subtitle: Text(
                  tr(context, 'Days ${p.startDay}–${p.endDay}', 'Días ${p.startDay}–${p.endDay}'),
                ),
                trailing: const Icon(Icons.edit_outlined, size: 18),
                onTap: () => _editPhase(context, ref, p),
              ),
            PrismListRow(
              leading: const Icon(Icons.tune),
              title: Text(tr(context, 'Custom phase layout', 'Fases personalizadas')),
              subtitle: Text(
                tr(context, 'Add your own phases with fixed days', 'Añade tus propias fases con días fijos'),
              ),
              onTap: () => showCyclePhaseEditor(context, null),
            ),
            PrismSwitchRow(
              title: tr(context, 'Show phase descriptions', 'Mostrar descripciones de fases'),
              subtitle: tr(context, 'Neutral, general information', 'Información general y neutral'),
              value: s.phaseInfo,
              onChanged: (v) => save({'phaseInfo': v}),
            ),
          ],
        ),
        _Group(
          title: tr(context, 'Calendar', 'Calendario'),
          icon: Icons.calendar_month_outlined,
          children: [
            _Label(tr(context, 'Week starts on', 'La semana empieza el')),
            CxChoice<int>(
              options: [
                (DateTime.monday, tr(context, 'Monday', 'Lunes')),
                (DateTime.sunday, tr(context, 'Sunday', 'Domingo')),
                (DateTime.saturday, tr(context, 'Saturday', 'Sábado')),
              ],
              value: s.firstWeekday,
              onChanged: (v) => save({'week': v ?? DateTime.monday}),
            ),
            _Label(tr(context, 'Open calendar in', 'Abrir el calendario en')),
            CxChoice<String>(
              options: [
                ('month', tr(context, 'Month', 'Mes')),
                ('week', tr(context, 'Week', 'Semana')),
                ('year', tr(context, 'Year', 'Año')),
              ],
              value: s.defaultView,
              onChanged: (v) => save({'view': v ?? 'month'}),
            ),
            PrismListRow(
              leading: const Icon(Icons.legend_toggle),
              title: Text(tr(context, 'Indicators', 'Indicadores')),
              trailing: Text('${s.indicators.length}/${cxIndicators.length}'),
              onTap: () => showCxIndicatorSheet(context),
            ),
          ],
        ),
        _Group(
          title: tr(context, 'Logging', 'Registro'),
          icon: Icons.edit_note,
          children: [
            Text(
              tr(context, 'Categories shown in the log sheet.', 'Categorías visibles en el registro.'),
              style: t.textTheme.bodySmall,
            ),
            for (final e in cxLogCategories.entries)
              PrismSwitchRow(
                title: cxL(context, e.value),
                value: s.categories.contains(e.key),
                onChanged: (v) {
                  final next = {...s.categories};
                  v ? next.add(e.key) : next.remove(e.key);
                  save({'categories': next.toList()});
                },
              ),
            _Label(tr(context, 'Temperature unit', 'Unidad de temperatura')),
            CxChoice<String>(
              options: const [('C', '°C'), ('F', '°F')],
              value: s.tempUnit,
              onChanged: (v) => save({'tempUnit': v ?? 'C'}),
            ),
          ],
        ),
        const _Symptoms(),
        _Group(
          title: tr(context, 'Predictions', 'Predicciones'),
          icon: Icons.auto_graph,
          children: [
            PrismSwitchRow(
              title: tr(context, 'Show estimates', 'Mostrar estimaciones'),
              subtitle: tr(
                context,
                'Estimated next $per, phases ahead and reminders that depend on them',
                'Próximo $per estimado, fases futuras y recordatorios que dependen de ellas',
              ),
              value: s.predictions,
              onChanged: (v) => save({'predict': v}),
            ),
            PrismSwitchRow(
              title: tr(context, 'Estimated fertile window', 'Ventana fértil estimada'),
              enabled: s.predictions,
              value: s.fertile,
              onChanged: (v) => save({'fertile': v}),
            ),
            Text(
              tr(
                context,
                'Estimates are ranges based on your past ${cyc}s. They are not contraception and can’t confirm or rule out pregnancy.',
                'Las estimaciones son rangos basados en tus ${cyc}s anteriores. No son anticoncepción y no confirman ni descartan un embarazo.',
              ),
              style: t.textTheme.bodySmall,
            ),
          ],
        ),
        const _Sections(),
        const _Headmates(),
        const _Reminders(),
        _Group(
          title: tr(context, 'Privacy', 'Privacidad'),
          icon: Icons.lock_outline,
          children: [
            PrismSwitchRow(
              title: tr(context, 'Discreet notifications', 'Notificaciones discretas'),
              subtitle: tr(
                context,
                'Notifications never mention periods or cycles',
                'Las notificaciones no mencionan periodos ni ciclos',
              ),
              value: s.discreet,
              onChanged: (v) => save({'discreet': v}),
            ),
            PrismSwitchRow(
              title: tr(context, 'Lock Cycle', 'Bloquear Ciclo'),
              subtitle: tr(
                context,
                'Ask for your device lock or Health PIN before opening',
                'Pedir el bloqueo del dispositivo o PIN de Salud al abrir',
              ),
              value: s.lock,
              onChanged: (v) => save({'lock': v}),
            ),
            Text(
              tr(
                context,
                'Cycle data stays on this device and in your own backups. It is never posted to the Bulletin Board, Stories or profiles.',
                'Los datos del ciclo se quedan en este dispositivo y en tus copias. Nunca se publican en el Tablón, Historias ni perfiles.',
              ),
              style: t.textTheme.bodySmall,
            ),
          ],
        ),
        _Group(
          title: tr(context, 'Data', 'Datos'),
          icon: Icons.storage_outlined,
          children: [
            PrismListRow(
              leading: const Icon(Icons.file_download_outlined),
              title: Text(tr(context, 'Import from another app', 'Importar de otra app')),
              onTap: () => context.push(AppRoutePaths.cycleImport),
            ),
            PrismListRow(
              leading: const Icon(Icons.delete_outline),
              title: Text(tr(context, 'Delete all detailed logs', 'Borrar todos los registros detallados')),
              subtitle: Text(
                tr(
                  context,
                  'Keeps recorded bleeding days so your history stays intact',
                  'Mantiene los días de sangrado para conservar el historial',
                ),
              ),
              onTap: () async {
                final ok = await PrismDialog.confirm(
                  context: context,
                  title: tr(context, 'Delete all logs?', '¿Borrar todos los registros?'),
                  message: tr(
                    context,
                    'Symptoms, feelings and notes logged in Cycle will be removed. This can’t be undone.',
                    'Se borrarán los síntomas, emociones y notas de Ciclo. No se puede deshacer.',
                  ),
                  confirmLabel: tr(context, 'Delete', 'Borrar'),
                  cancelLabel: tr(context, 'Cancel', 'Cancelar'),
                  destructive: true,
                );
                if (!ok) return;
                final n = await a.deleteAllLogs();
                if (context.mounted) {
                  PrismToast.show(context, message: tr(context, '$n logs deleted', '$n registros borrados'));
                }
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Future<void> _editPhase(BuildContext context, WidgetRef ref, CyclePhase p) async {
    final a = ref.read(cxActionsProvider);
    final key = p.key;
    await PrismSheet.show<void>(
      context: context,
      title: p.name,
      builder: (ctx) => Consumer(
        builder: (ctx, ref, _) {
          final s2 = ref.watch(cxSettingsProvider);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PrismListRow(
                leading: const Icon(Icons.drive_file_rename_outline),
                title: Text(tr(ctx, 'Rename', 'Renombrar')),
                trailing: Text(s2.phaseName(key) ?? ''),
                onTap: () async {
                  final v = await cxAsk(
                    ctx,
                    tr(ctx, 'Phase name', 'Nombre de la fase'),
                    initial: s2.phaseName(key) ?? '',
                  );
                  if (v == null) return;
                  final names = {
                    for (final e in ((s2.record?.fields['phaseNames'] as Map?) ?? const {}).entries)
                      if (e.key is String && e.value is String) e.key as String: e.value as String,
                  };
                  v.trim().isEmpty ? names.remove(key) : names[key] = v.trim();
                  await a.saveSettings({'phaseNames': names});
                },
              ),
              const SizedBox(height: 8),
              Text(tr(ctx, 'Colour', 'Color'), style: Theme.of(ctx).textTheme.labelLarge),
              const SizedBox(height: 6),
              ColorChoiceRow(
                value: s2.phaseColor(key),
                onChanged: (v) {
                  final colors = {
                    for (final e in ((s2.record?.fields['phaseColors'] as Map?) ?? const {}).entries)
                      if (e.key is String && e.value is num) e.key as String: (e.value as num).toInt(),
                  }..[key] = v;
                  a.saveSettings({'phaseColors': colors});
                },
              ),
              const SizedBox(height: 8),
              PrismButton(
                label: tr(
                  ctx,
                  'Use theme colour and default name',
                  'Usar color del tema y nombre por defecto',
                ),
                icon: Icons.restart_alt,
                onPressed: () {
                  final names = Map<String, Object?>.from(
                    (s2.record?.fields['phaseNames'] as Map?) ?? const {},
                  )..remove(key);
                  final colors = Map<String, Object?>.from(
                    (s2.record?.fields['phaseColors'] as Map?) ?? const {},
                  )..remove(key);
                  a.saveSettings({'phaseNames': names, 'phaseColors': colors});
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children, this.icon});
  final String title;
  final List<Widget> children;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => CxSection(
    title: title,
    icon: icon,
    child: PrismSurface(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    ),
  );
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10, bottom: 6),
    child: Text(text, style: Theme.of(context).textTheme.labelLarge),
  );
}

class _Symptoms extends ConsumerWidget {
  const _Symptoms();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(cxSettingsProvider);
    final a = ref.read(cxActionsProvider);
    final custom = ref.watch(cxCustomSymptomsProvider);
    return _Group(
      title: tr(context, 'Symptoms', 'Síntomas'),
      icon: Icons.healing_outlined,
      children: [
        PrismListRow(
          leading: const Icon(Icons.visibility_outlined),
          title: Text(tr(context, 'Shown symptoms', 'Síntomas visibles')),
          subtitle: Text(
            s.hiddenSymptoms.isEmpty
                ? tr(context, 'All built-in symptoms', 'Todos los síntomas incluidos')
                : tr(context, '${s.hiddenSymptoms.length} hidden', '${s.hiddenSymptoms.length} ocultos'),
          ),
          onTap: () => PrismSheet.show<void>(
            context: context,
            title: tr(context, 'Shown symptoms', 'Síntomas visibles'),
            builder: (ctx) => Consumer(
              builder: (ctx, ref, _) {
                final hidden = ref.watch(cxSettingsProvider).hiddenSymptoms;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      tr(
                        ctx,
                        'Tap to hide or show. Old logs keep their symptoms.',
                        'Toca para ocultar o mostrar. Los registros antiguos los conservan.',
                      ),
                      style: Theme.of(ctx).textTheme.bodySmall,
                    ),
                    for (final cat in cxSymptomCategories)
                      if (cat.key != 'legacy_mood') ...[
                        _Label(cxL(ctx, cat.label)),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final e in cat.symptoms.entries)
                              PrismChip(
                                label: cxL(ctx, e.value),
                                selected: !hidden.contains(e.key),
                                onTap: () {
                                  final next = {...hidden};
                                  next.contains(e.key) ? next.remove(e.key) : next.add(e.key);
                                  a.saveSettings({'hiddenSym': next.toList()});
                                },
                              ),
                          ],
                        ),
                      ],
                  ],
                );
              },
            ),
          ),
        ),
        for (final r in custom)
          PrismListRow(
            leading: const Icon(Icons.label_outline),
            title: Text(r.title),
            trailing: PrismIconButton(
              icon: Icons.delete_outline,
              tooltip: tr(context, 'Delete', 'Borrar'),
              onPressed: () => a.deleteCustomSymptom(r),
            ),
          ),
        PrismListRow(
          leading: const Icon(Icons.add),
          title: Text(tr(context, 'Add a custom symptom', 'Añadir un síntoma propio')),
          onTap: () async {
            final v = await cxAsk(context, tr(context, 'Symptom name', 'Nombre del síntoma'));
            if (v != null) await a.addCustomSymptom(v);
          },
        ),
      ],
    );
  }
}

class _Sections extends ConsumerWidget {
  const _Sections();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(cxSettingsProvider);
    final a = ref.read(cxActionsProvider);
    final order = cxSectionOrder(s);
    void move(int i, int d) {
      final next = [...order];
      final x = next.removeAt(i);
      next.insert(i + d, x);
      a.saveSettings({'order': next});
    }

    return _Group(
      title: tr(context, 'Overview sections', 'Secciones de la vista general'),
      icon: Icons.dashboard_customize_outlined,
      children: [
        for (final (i, k) in order.indexed)
          Row(
            children: [
              Expanded(
                child: PrismSwitchRow(
                  title: cxL(context, cxDashboardSections[k]!),
                  value: !s.hiddenSections.contains(k),
                  onChanged: (v) {
                    final next = {...s.hiddenSections};
                    v ? next.remove(k) : next.add(k);
                    a.saveSettings({'hidden': next.toList()});
                  },
                ),
              ),
              PrismIconButton(
                icon: Icons.arrow_upward,
                tooltip: tr(context, 'Move up', 'Subir'),
                onPressed: () => i == 0 ? null : move(i, -1),
              ),
              PrismIconButton(
                icon: Icons.arrow_downward,
                tooltip: tr(context, 'Move down', 'Bajar'),
                onPressed: () => i == order.length - 1 ? null : move(i, 1),
              ),
            ],
          ),
      ],
    );
  }
}

class _Headmates extends ConsumerWidget {
  const _Headmates();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(cxSettingsProvider);
    final a = ref.read(cxActionsProvider);
    final notes = {for (final n in ref.watch(cxMemberNotesProvider)) n.memberId: n};
    final members = ref.watch(userVisibleMembersProvider).value ?? const <Member>[];
    final withNotes = [
      for (final m in members)
        if (notes.containsKey(m.id)) m,
    ];
    return _Group(
      title: tr(context, 'Headmates', 'Headmates'),
      icon: Icons.people_outline,
      children: [
        PrismSwitchRow(
          title: tr(
            context,
            'Attribute new logs to the fronter',
            'Atribuir registros nuevos a quien está al frente',
          ),
          subtitle: tr(
            context,
            'You can still change or clear it on each log. There is one shared body cycle.',
            'Puedes cambiarlo o quitarlo en cada registro. Hay un solo ciclo compartido del cuerpo.',
          ),
          value: s.autoAttribute,
          onChanged: (v) => a.saveSettings({'autoAttr': v}),
        ),
        for (final m in withNotes)
          PrismListRow(
            leading: const Icon(Icons.sticky_note_2_outlined),
            title: Text(memberLabel(m)),
            subtitle: Text(
              [
                if (notes[m.id]!.isPrivate) tr(context, 'Private', 'Privado'),
                ...notes[m.id]!.comfort.map(
                  (c) => cxCareOptions[c] == null ? c : cxL(context, cxCareOptions[c]!),
                ),
              ].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            onTap: () => _editNotes(context, m.id),
          ),
        PrismListRow(
          leading: const Icon(Icons.add),
          title: Text(tr(context, 'Notes & comfort for a headmate', 'Notas y confort para un headmate')),
          onTap: () async {
            String? picked;
            await PrismSheet.show<void>(
              context: context,
              title: tr(context, 'Choose headmate', 'Elegir headmate'),
              builder: (ctx) => TrackerMemberPicker(
                label: tr(ctx, 'Headmate', 'Headmate'),
                value: null,
                onChanged: (v) {
                  picked = v;
                  Navigator.of(ctx).pop();
                },
              ),
            );
            if (picked != null && context.mounted) await _editNotes(context, picked!);
          },
        ),
      ],
    );
  }

  Future<void> _editNotes(BuildContext context, String memberId) => PrismSheet.show<void>(
    context: context,
    title: tr(context, 'Notes & comfort', 'Notas y confort'),
    builder: (ctx) => _NotesEditor(memberId: memberId),
  );
}

class _NotesEditor extends ConsumerStatefulWidget {
  const _NotesEditor({required this.memberId});
  final String memberId;

  @override
  ConsumerState<_NotesEditor> createState() => _NotesEditorState();
}

class _NotesEditorState extends ConsumerState<_NotesEditor> {
  late final CxMemberNotes? _existing = ref
      .read(cxMemberNotesProvider)
      .where((n) => n.memberId == widget.memberId)
      .firstOrNull;
  late final _text = TextEditingController(text: _existing?.notes ?? '');
  late final Set<String> _comfort = {...?_existing?.comfort};
  late bool _private = _existing?.isPrivate ?? false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PrismTextField(
        controller: _text,
        labelText: tr(context, 'What helps, what to avoid…', 'Qué ayuda, qué evitar…'),
        maxLines: 4,
      ),
      _Label(tr(context, 'Comfort preferences', 'Preferencias de confort')),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final e in cxCareOptions.entries)
            PrismChip(
              label: cxL(context, e.value),
              selected: _comfort.contains(e.key),
              onTap: () =>
                  setState(() => _comfort.contains(e.key) ? _comfort.remove(e.key) : _comfort.add(e.key)),
            ),
        ],
      ),
      PrismSwitchRow(
        title: tr(context, 'Private to this headmate', 'Privado para este headmate'),
        value: _private,
        onChanged: (v) => setState(() => _private = v),
      ),
      const SizedBox(height: 8),
      PrismButton(
        label: tr(context, 'Save', 'Guardar'),
        tone: PrismButtonTone.filled,
        onPressed: () async {
          await ref
              .read(cxActionsProvider)
              .saveMemberNotes(
                widget.memberId,
                notes: _text.text.trim().isEmpty ? null : _text.text.trim(),
                comfort: _comfort.toList(),
                isPrivate: _private,
              );
          if (context.mounted) Navigator.of(context).pop();
        },
      ),
    ],
  );
}

class _Reminders extends ConsumerWidget {
  const _Reminders();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rs = ref.watch(cxRemindersProvider);
    final a = ref.read(cxActionsProvider);
    String time(int m) => TimeOfDay(hour: m ~/ 60, minute: m % 60).format(context);
    return _Group(
      title: tr(context, 'Reminders', 'Recordatorios'),
      icon: Icons.notifications_none,
      children: [
        if (rs.isEmpty)
          Text(
            tr(
              context,
              'No reminders. Nothing is sent unless you add one.',
              'Sin recordatorios. No se envía nada si no añades uno.',
            ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        for (final r in rs)
          PrismListRow(
            leading: Icon(r.enabled ? Icons.notifications_active_outlined : Icons.notifications_off_outlined),
            title: Text(
              r.title.trim().isNotEmpty
                  ? r.title
                  : cxL(context, cxReminderTypes[r.type] ?? cxReminderTypes['custom']!),
            ),
            subtitle: Text(
              [
                time(r.minutes),
                if (r.type == 'upcoming')
                  tr(context, '${r.daysBefore} days before', '${r.daysBefore} días antes'),
              ].join(' · '),
            ),
            onTap: () => showCxReminderEditor(context, r),
            trailing: PrismIconButton(
              icon: Icons.delete_outline,
              tooltip: tr(context, 'Delete', 'Borrar'),
              onPressed: () => a.deleteReminder(r),
            ),
          ),
        PrismListRow(
          leading: const Icon(Icons.add_alert_outlined),
          title: Text(tr(context, 'Add reminder', 'Añadir recordatorio')),
          onTap: () => showCxReminderEditor(context, null),
        ),
      ],
    );
  }
}

Future<void> showCxReminderEditor(BuildContext context, CxReminder? r) => PrismSheet.show<void>(
  context: context,
  title: r == null
      ? tr(context, 'New reminder', 'Nuevo recordatorio')
      : tr(context, 'Reminder', 'Recordatorio'),
  builder: (ctx) => _ReminderEditor(existing: r),
);

class _ReminderEditor extends ConsumerStatefulWidget {
  const _ReminderEditor({this.existing});
  final CxReminder? existing;

  @override
  ConsumerState<_ReminderEditor> createState() => _ReminderEditorState();
}

class _ReminderEditorState extends ConsumerState<_ReminderEditor> {
  late String _type = widget.existing?.type ?? 'daily';
  late int _min = widget.existing?.minutes ?? 20 * 60;
  late int _before = widget.existing?.daysBefore ?? 2;
  late final Set<int> _days = {...?widget.existing?.weekdays};
  late bool _on = widget.existing?.enabled ?? true;
  late final _title = TextEditingController(text: widget.existing?.title ?? '');
  late final _body = TextEditingController(text: widget.existing?.body ?? '');

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  bool get _repeating => !{'upcoming', 'start', 'end'}.contains(_type);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final predictions = ref.watch(cxSettingsProvider).predictions;
    final wd = MaterialLocalizations.of(context).narrowWeekdays;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final e in cxReminderTypes.entries)
              PrismChip(
                label: cxL(context, e.value),
                selected: _type == e.key,
                onTap: () => setState(() => _type = e.key),
              ),
          ],
        ),
        if (!predictions && {'upcoming', 'start'}.contains(_type))
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              tr(
                context,
                'This needs estimates, which are turned off.',
                'Necesita estimaciones, que están desactivadas.',
              ),
              style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.error),
            ),
          ),
        const SizedBox(height: 8),
        PrismListRow(
          leading: const Icon(Icons.schedule),
          title: Text(tr(context, 'Time', 'Hora')),
          trailing: Text(TimeOfDay(hour: _min ~/ 60, minute: _min % 60).format(context)),
          onTap: () async {
            final v = await showPrismTimePicker(
              context: context,
              initialTime: TimeOfDay(hour: _min ~/ 60, minute: _min % 60),
            );
            if (v != null) setState(() => _min = v.hour * 60 + v.minute);
          },
        ),
        if (_type == 'upcoming') ...[
          _Label(
            tr(context, 'Days before the earliest estimate', 'Días antes de la estimación más temprana'),
          ),
          CxChoice<int>(
            options: [
              for (final d in const [0, 1, 2, 3, 5, 7]) (d, '$d'),
            ],
            value: _before,
            onChanged: (v) => setState(() => _before = v ?? 2),
          ),
        ],
        PrismReveal(open: _repeating, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          _Label(tr(context, 'Days (none = every day)', 'Días (ninguno = todos)')),
          Wrap(
            spacing: 6,
            children: [
              for (var d = 1; d <= 7; d++)
                PrismChip(
                  label: wd[d % 7],
                  selected: _days.contains(d),
                  onTap: () => setState(() => _days.contains(d) ? _days.remove(d) : _days.add(d)),
                ),
            ],
          ),
        ])),
        const SizedBox(height: 10),
        PrismTextField(
          controller: _title,
          labelText: tr(context, 'Custom title (optional)', 'Título propio (opcional)'),
        ),
        const SizedBox(height: 8),
        PrismTextField(
          controller: _body,
          labelText: tr(context, 'Custom text (optional)', 'Texto propio (opcional)'),
        ),
        PrismSwitchRow(
          title: tr(context, 'On', 'Activado'),
          value: _on,
          onChanged: (v) => setState(() => _on = v),
        ),
        Text(
          tr(
            context,
            'Discreet wording is used unless you write your own, and when discreet notifications are on.',
            'Se usa un texto discreto salvo que escribas el tuyo, y cuando las notificaciones discretas están activadas.',
          ),
          style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 10),
        PrismButton(
          label: tr(context, 'Save', 'Guardar'),
          tone: PrismButtonTone.filled,
          onPressed: () async {
            await ref
                .read(cxActionsProvider)
                .saveReminder(
                  existing: widget.existing,
                  title: _title.text.trim(),
                  body: _body.text.trim().isEmpty ? null : _body.text.trim(),
                  fields: {
                    'type': _type,
                    'min': _min,
                    'before': _before,
                    'days': (_days.toList()..sort()),
                    'on': _on,
                  },
                );
            if (context.mounted) Navigator.of(context).pop();
          },
        ),
      ],
    );
  }
}
