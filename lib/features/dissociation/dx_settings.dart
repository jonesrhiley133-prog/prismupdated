import 'package:prism_plurality/shared/widgets/prism_reveal.dart';
import 'dart:convert';

import 'package:prism_plurality/domain/models/contact.dart';
import 'package:prism_plurality/features/contacts/providers/contact_providers.dart';
import 'package:prism_plurality/features/dissociation/dx_builder.dart';
import 'package:prism_plurality/features/dissociation/dx_data.dart';
import 'package:prism_plurality/features/dissociation/dx_overview.dart';
import 'package:prism_plurality/features/dissociation/dx_timeline.dart' show dxShareText;
import 'package:prism_plurality/features/dissociation/dx_widgets.dart';
import 'package:prism_plurality/features/settings/views/feature_data_screen.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

class DxSettingsPage extends ConsumerWidget {
  const DxSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = dxEs(context);
    final s = ref.watch(dxSettingsProvider);
    final a = ref.read(dxActionsProvider);
    final templates = ref.watch(dxTemplatesProvider(es));
    void set(String k, Object? v) => a.saveSettings({k: v});

    Future<void> text(String key, String title, String? current, {String? hint}) async {
      final c = TextEditingController(text: current ?? '');
      final v = await PrismDialog.show<String>(
        context: context,
        title: title,
        builder: (ctx) => PrismTextField(controller: c, autofocus: true, hintText: hint),
        actions: [
          Builder(
            builder: (ctx) => PrismButton(
              label: tr(ctx, 'Save', 'Guardar'),
              tone: PrismButtonTone.filled,
              onPressed: () => Navigator.of(ctx).pop(c.text),
            ),
          ),
        ],
      );
      if (v != null) set(key, v.trim().isEmpty ? null : v.trim());
    }

    Future<void> term(String key, String title, String fallback) async {
      final c = TextEditingController(text: s.term(key, ''));
      final v = await PrismDialog.show<String>(
        context: context,
        title: title,
        builder: (ctx) => PrismTextField(controller: c, autofocus: true, hintText: fallback),
        actions: [
          Builder(
            builder: (ctx) => PrismButton(
              label: tr(ctx, 'Save', 'Guardar'),
              tone: PrismButtonTone.filled,
              onPressed: () => Navigator.of(ctx).pop(c.text),
            ),
          ),
        ],
      );
      if (v == null) return;
      final terms = {
        ...s.f['terms'] is Map ? (s.f['terms'] as Map).cast<String, Object?>() : <String, Object?>{},
      };
      v.trim().isEmpty ? terms.remove(key) : terms[key] = v.trim();
      set('terms', terms);
    }

    Future<String?> pickTime(String? current) async {
      final parts = (current ?? '20:00').split(':');
      final t = await showPrismTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: int.tryParse(parts.first) ?? 20, minute: int.tryParse(parts.last) ?? 0),
      );
      if (t == null) return null;
      return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    }

    Widget rows(List<Widget> children) => DxPanel(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(children: children),
    );

    final wd = es ? ['L', 'M', 'X', 'J', 'V', 'S', 'D'] : ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final days = s.checkInDays.isEmpty ? [1, 2, 3, 4, 5, 6, 7] : s.checkInDays;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(tr(context, 'Personalize', 'Personalizar')),
        rows([
          PrismListRow(
            leading: const Icon(Icons.badge_outlined),
            title: Text(tr(context, 'Feature name', 'Nombre de la sección')),
            subtitle: Text(s.featureName(es)),
            showChevron: true,
            onTap: () => term(
              'feature',
              tr(context, 'Feature name', 'Nombre de la sección'),
              es ? 'Disociación' : 'Dissociation',
            ),
          ),
          PrismListRow(
            leading: const Icon(Icons.translate),
            title: Text(tr(context, 'Word for an entry', 'Palabra para una entrada')),
            subtitle: Text(s.episodeWord(es)),
            showChevron: true,
            onTap: () => term(
              'episode',
              tr(context, 'Word for an entry', 'Palabra para una entrada'),
              es ? 'experiencia' : 'experience',
            ),
          ),
          PrismListRow(
            leading: const Icon(Icons.spa_outlined),
            title: Text(tr(context, 'Word for grounding', 'Palabra para anclaje')),
            subtitle: Text(s.groundingWord(es)),
            showChevron: true,
            onTap: () => term(
              'grounding',
              tr(context, 'Word for grounding', 'Palabra para anclaje'),
              es ? 'Anclaje' : 'Grounding',
            ),
          ),
          PrismListRow(
            leading: const Icon(Icons.tab_outlined),
            title: Text(tr(context, 'Tab names', 'Nombres de pestañas')),
            showChevron: true,
            onTap: () => _tabNames(context, ref),
          ),
          PrismSwitchRow(
            icon: Icons.schedule,
            title: tr(context, '24-hour time', 'Formato 24 horas'),
            value: s.h24,
            onChanged: (v) => set('h24', v),
          ),
          PrismListRow(
            leading: const Icon(Icons.dashboard_customize_outlined),
            title: Text(tr(context, 'Overview layout', 'Diseño del resumen')),
            showChevron: true,
            onTap: () => showDxOverviewCustomizer(context),
          ),
          PrismSwitchRow(
            icon: Icons.sticky_note_2_outlined,
            title: tr(context, 'Personal note on Overview', 'Nota personal en el resumen'),
            value: s.showNote,
            onChanged: (v) => set('showNote', v),
          ),
        ]),
        _Header(tr(context, 'Logging', 'Registro')),
        rows([
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: PrismSelect<String>(
              value: s.defaultMode,
              labelText: tr(context, 'Default mode', 'Modo predeterminado'),
              items: [
                PrismSelectItem(value: 'quick', label: tr(context, 'Quick', 'Rápido')),
                PrismSelectItem(value: 'detailed', label: tr(context, 'Detailed', 'Detallado')),
              ],
              onChanged: (v) => set('mode', v),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
            child: PrismSelect<String>(
              value: dxTemplateById(templates, s.defaultTemplate).id,
              labelText: tr(context, 'Default template', 'Plantilla predeterminada'),
              items: [for (final t in templates) PrismSelectItem(value: t.id, label: t.name)],
              onChanged: (v) => set('tpl', v),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
            child: PrismSelect<String>(
              value: s.scale,
              labelText: tr(context, 'Intensity scale', 'Escala de intensidad'),
              items: [for (final x in dxScales) PrismSelectItem(value: x.key, label: es ? x.es : x.en)],
              onChanged: (v) => set('scale', v),
            ),
          ),
          if (s.scale == 'custom')
            PrismListRow(
              leading: const Icon(Icons.edit_note),
              title: Text(tr(context, 'Custom intensity labels', 'Etiquetas propias')),
              subtitle: Text(dxScaleSteps('custom', es, s.customScale).join(' · ')),
              showChevron: true,
              onTap: () async {
                final c = TextEditingController(text: dxScaleSteps('custom', es, s.customScale).join('\n'));
                final v = await PrismDialog.show<String>(
                  context: context,
                  title: tr(
                    context,
                    'One label per line, mildest first',
                    'Una etiqueta por línea, de menor a mayor',
                  ),
                  builder: (ctx) => PrismTextField(controller: c, minLines: 4, maxLines: 10),
                  actions: [
                    Builder(
                      builder: (ctx) => PrismButton(
                        label: tr(ctx, 'Save', 'Guardar'),
                        tone: PrismButtonTone.filled,
                        onPressed: () => Navigator.of(ctx).pop(c.text),
                      ),
                    ),
                  ],
                );
                if (v != null) {
                  set(
                    'customScale',
                    [
                      for (final l in v.split('\n'))
                        if (l.trim().isNotEmpty) l.trim(),
                    ].take(10).toList(),
                  );
                }
              },
            ),
          PrismSwitchRow(
            icon: Icons.person_pin_outlined,
            title: tr(context, 'Suggest the current fronter', 'Sugerir a quien está al frente'),
            subtitle: tr(
              context,
              'Pre-fills “who”. You can always change it.',
              'Rellena «quién». Siempre puedes cambiarlo.',
            ),
            value: s.autoFronter,
            onChanged: (v) => set('autoFronter', v),
          ),
          PrismListRow(
            leading: const Icon(Icons.build_outlined),
            title: Text(tr(context, 'Log Builder & templates', 'Constructor y plantillas')),
            showChevron: true,
            onTap: () => showDxBuilder(context),
          ),
          PrismListRow(
            leading: const Icon(Icons.local_library_outlined),
            title: Text(tr(context, 'Descriptor library', 'Biblioteca de descriptores')),
            showChevron: true,
            onTap: () => showDxLibrary(context),
          ),
        ]),
        _Header(tr(context, 'Comfort', 'Comodidad')),
        rows([
          PrismSwitchRow(
            icon: Icons.visibility_off_outlined,
            title: tr(context, 'Low-stimulation mode', 'Modo de baja estimulación'),
            subtitle: tr(
              context,
              'Fewer things on screen, no animations, bigger buttons.',
              'Menos elementos, sin animaciones, botones más grandes.',
            ),
            value: s.lowStim,
            onChanged: (v) => set('lowStim', v),
          ),
          PrismReveal(open: s.lowStim, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            PrismSwitchRow(
              title: tr(context, '— Hide charts', '— Ocultar gráficos'),
              value: s.lowStimHideCharts,
              onChanged: (v) => set('lsCharts', v),
            ),
            PrismSwitchRow(
              title: tr(context, '— Larger buttons', '— Botones más grandes'),
              value: s.lowStimLargeButtons,
              onChanged: (v) => set('lsLarge', v),
            ),
            PrismSwitchRow(
              title: tr(context, '— Higher contrast', '— Más contraste'),
              value: s.lowStimHighContrast,
              onChanged: (v) => set('lsContrast', v),
            ),
            PrismSwitchRow(
              title: tr(context, '— Pause reminders', '— Pausar recordatorios'),
              value: s.lowStimMuteNotifications,
              onChanged: (v) => set('lsMute', v),
            ),
          ])),
          PrismSwitchRow(
            icon: Icons.motion_photos_off_outlined,
            title: tr(context, 'Reduce motion', 'Reducir movimiento'),
            value: s.reducedMotion,
            onChanged: (v) => set('motion', v),
          ),
          PrismSwitchRow(
            icon: Icons.bar_chart,
            title: tr(context, 'Show charts', 'Mostrar gráficos'),
            value: s.showCharts,
            onChanged: (v) => set('charts', v),
          ),
          PrismSwitchRow(
            icon: Icons.pin_outlined,
            title: tr(context, 'Show numbers and counts', 'Mostrar números y recuentos'),
            value: s.showNumbers,
            onChanged: (v) => set('numbers', v),
          ),
          PrismSwitchRow(
            icon: Icons.history_toggle_off,
            title: tr(context, 'Hide past entries', 'Ocultar entradas pasadas'),
            subtitle: tr(
              context,
              'Keeps them saved, just out of sight.',
              'Siguen guardadas, solo fuera de la vista.',
            ),
            value: s.hideHistory,
            onChanged: (v) => set('hideHist', v),
          ),
        ]),
        _Header(s.groundingWord(es)),
        rows([
          PrismSwitchRow(
            icon: Icons.rate_review_outlined,
            title: tr(context, 'Offer to note how it went', 'Ofrecer anotar cómo fue'),
            subtitle: tr(context, 'Always optional.', 'Siempre opcional.'),
            value: s.askFeedback,
            onChanged: (v) => set('gFeedback', v),
          ),
          PrismSwitchRow(
            icon: Icons.history,
            title: tr(context, 'Show grounding notes', 'Mostrar notas de anclaje'),
            value: s.showGroundingHistory,
            onChanged: (v) => set('groundHist', v),
          ),
          PrismListRow(
            leading: const Icon(Icons.contacts_outlined),
            title: Text(tr(context, 'Trusted contacts', 'Contactos de confianza')),
            subtitle: Text(
              s.trustedContacts.isEmpty
                  ? tr(context, 'None chosen', 'Ninguno')
                  : tr(context, '${s.trustedContacts.length} chosen', '${s.trustedContacts.length} elegidos'),
            ),
            showChevron: true,
            onTap: () => _contacts(context, ref),
          ),
        ]),
        _Header(tr(context, 'Reminders', 'Recordatorios')),
        rows([
          PrismSwitchRow(
            icon: Icons.notifications_none,
            title: tr(context, 'Check-in reminders', 'Recordatorios para registrar'),
            value: s.remindCheckIn,
            onChanged: (v) => set('nCheck', v),
          ),
          PrismReveal(open: s.remindCheckIn, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in s.checkInTimes)
                    PrismChip(
                      label: t,
                      selected: true,
                      onTap: () => set('nTimes', [...s.checkInTimes]..remove(t)),
                    ),
                  PrismChip(
                    label: tr(context, 'Add time', 'Añadir hora'),
                    avatar: const Icon(Icons.add, size: 16),
                    selected: false,
                    onTap: () async {
                      final t = await pickTime(null);
                      if (t != null) set('nTimes', ({...s.checkInTimes, t}.toList()..sort()));
                    },
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Wrap(
                spacing: 6,
                children: [
                  for (var d = 1; d <= 7; d++)
                    PrismChip(
                      label: wd[d - 1],
                      selected: days.contains(d),
                      onTap: () {
                        final l = [...days];
                        if (!l.remove(d)) l.add(d);
                        set('nDays', l..sort());
                      },
                    ),
                ],
              ),
            ),
          ])),
          PrismSwitchRow(
            icon: Icons.drafts_outlined,
            title: tr(context, 'Remind me about drafts', 'Recordar borradores'),
            subtitle: tr(
              context,
              'Once a day while drafts are waiting.',
              'Una vez al día mientras haya borradores.',
            ),
            value: s.remindDrafts,
            onChanged: (v) => set('nDraft', v),
          ),
          PrismSwitchRow(
            icon: Icons.spa_outlined,
            title: tr(context, 'Daily grounding reminder', 'Recordatorio diario de anclaje'),
            value: s.remindGrounding,
            onChanged: (v) => set('nGround', v),
          ),
          PrismReveal(open: s.remindGrounding, child: PrismListRow(
              leading: const SizedBox(width: 24),
              title: Text(tr(context, 'Time', 'Hora')),
              trailing: Text(s.groundingTime ?? '12:00'),
              onTap: () async {
                final t = await pickTime(s.groundingTime ?? '12:00');
                if (t != null) set('nGroundTime', t);
              },
            )),
          PrismListRow(
            leading: const Icon(Icons.bedtime_outlined),
            title: Text(tr(context, 'Quiet hours', 'Horas de silencio')),
            subtitle: Text(
              s.quietFrom == null
                  ? tr(context, 'Off', 'Desactivadas')
                  : '${s.quietFrom} – ${s.quietTo ?? '07:00'}',
            ),
            trailing: s.quietFrom == null
                ? null
                : PrismIconButton(
                    icon: Icons.close,
                    tooltip: tr(context, 'Turn off', 'Desactivar'),
                    onPressed: () => a.saveSettings({'qFrom': null, 'qTo': null}),
                  ),
            onTap: () async {
              final f = await pickTime(s.quietFrom ?? '22:00');
              if (f == null || !context.mounted) return;
              final t = await pickTime(s.quietTo ?? '07:00');
              if (t != null) await a.saveSettings({'qFrom': f, 'qTo': t});
            },
          ),
          PrismSwitchRow(
            icon: Icons.privacy_tip_outlined,
            title: tr(context, 'Discreet wording', 'Texto discreto'),
            subtitle: tr(
              context,
              'Notifications never mention dissociation.',
              'Los avisos nunca mencionan la disociación.',
            ),
            value: s.discreetNotifications,
            onChanged: (v) => set('nDiscreet', v),
          ),
          PrismListRow(
            leading: const Icon(Icons.title),
            title: Text(tr(context, 'Custom reminder text', 'Texto propio del aviso')),
            subtitle: Text(
              s.notificationTitle ?? tr(context, 'A gentle check-in', 'Un pequeño momento para ti'),
            ),
            showChevron: true,
            onTap: () =>
                text('nTitle', tr(context, 'Reminder title', 'Título del aviso'), s.notificationTitle),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
          child: DxHint(
            tr(
              context,
              'Reminders are off until you turn them on, and never predict or judge anything.',
              'Los recordatorios están apagados hasta que los actives y nunca predicen ni juzgan.',
            ),
          ),
        ),
        _Header(tr(context, 'Privacy', 'Privacidad')),
        rows([
          PrismSwitchRow(
            icon: Icons.lock_outline,
            title: tr(context, 'Lock this section', 'Bloquear esta sección'),
            subtitle: tr(
              context,
              'Ask for the app PIN or biometrics on opening.',
              'Pide el PIN o biometría al abrir.',
            ),
            value: s.lock,
            onChanged: (v) => set('lock', v),
          ),
          PrismSwitchRow(
            icon: Icons.visibility_outlined,
            title: tr(context, 'Show private entries', 'Mostrar entradas privadas'),
            value: s.showPrivate,
            onChanged: (v) => set('showPrivate', v),
          ),
          PrismSwitchRow(
            icon: Icons.widgets_outlined,
            title: tr(context, 'Discreet home widgets', 'Widgets discretos'),
            subtitle: tr(
              context,
              'Widgets never show entry details unless you turn this off.',
              'Los widgets no muestran detalles salvo que lo desactives.',
            ),
            value: s.widgetsDiscreet,
            onChanged: (v) => set('widgetDiscreet', v),
          ),
          PrismSwitchRow(
            icon: Icons.backup_outlined,
            title: tr(context, 'Leave out of app exports', 'Excluir de las exportaciones'),
            subtitle: tr(
              context,
              'Applies to Prism’s data export files.',
              'Se aplica a los archivos de exportación de Prism.',
            ),
            value: s.hideInExports,
            onChanged: (v) => set('noExport', v),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: PrismSelect<int>(
              value: s.retentionDays ?? 0,
              labelText: tr(context, 'Keep entries for', 'Conservar entradas durante'),
              items: [
                PrismSelectItem(value: 0, label: tr(context, 'Forever', 'Siempre')),
                for (final d in const [30, 90, 180, 365, 730])
                  PrismSelectItem(
                    value: d,
                    label: d < 365
                        ? tr(context, '$d days', '$d días')
                        : tr(context, '${d ~/ 365} year(s)', '${d ~/ 365} año(s)'),
                  ),
              ],
              onChanged: (v) async {
                if ((v ?? 0) == 0) return set('retain', null);
                final ok = await PrismDialog.confirm(
                  context: context,
                  title: tr(
                    context,
                    'Delete older entries automatically?',
                    '¿Eliminar entradas antiguas automáticamente?',
                  ),
                  message: tr(
                    context,
                    'Entries older than this will be permanently deleted when you open this section.',
                    'Las entradas más antiguas se eliminarán para siempre al abrir esta sección.',
                  ),
                  confirmLabel: tr(context, 'Turn on', 'Activar'),
                  destructive: true,
                );
                if (!ok) return;
                await a.saveSettings({'retain': v});
                final n = await a.applyRetention();
                if (context.mounted && n > 0) {
                  PrismToast.show(context, message: tr(context, '$n deleted', '$n eliminadas'));
                }
              },
            ),
          ),
          PrismListRow(
            leading: const Icon(Icons.file_download_outlined),
            title: Text(tr(context, 'Export my entries', 'Exportar mis entradas')),
            subtitle: Text(
              tr(
                context,
                'JSON, to keep or move. You choose what’s included.',
                'JSON, para guardar o mover. Tú eliges qué incluir.',
              ),
            ),
            showChevron: true,
            onTap: () => _export(context, ref),
          ),
          PrismListRow(
            leading: const Icon(Icons.storage_outlined),
            title: Text(tr(context, 'Backup & data', 'Copia y datos')),
            showChevron: true,
            onTap: () => openFeatureData(context, 'dissociation'),
          ),
          PrismListRow(
            leading: const Icon(Icons.delete_forever_outlined),
            title: Text(tr(context, 'Delete everything here', 'Eliminar todo aquí')),
            destructive: true,
            onTap: () async {
              final ok = await PrismDialog.confirm(
                context: context,
                title: tr(
                  context,
                  'Delete all Dissociation data?',
                  '¿Eliminar todos los datos de Disociación?',
                ),
                message: tr(
                  context,
                  'Every entry, draft, template, descriptor, card and setting here will be permanently removed.',
                  'Se eliminarán para siempre todas las entradas, borradores, plantillas, descriptores, tarjetas y ajustes.',
                ),
                confirmLabel: tr(context, 'Delete everything', 'Eliminar todo'),
                destructive: true,
              );
              if (!ok) return;
              await a.deleteAll();
              if (context.mounted) PrismToast.show(context, message: tr(context, 'Deleted', 'Eliminado'));
            },
          ),
        ]),
        const SizedBox(height: 10),
        DxHint(
          tr(
            context,
            'Everything stays on this device and in your own encrypted backups. Nothing is shown on profiles or feeds, and nothing is sent to analytics or AI services.',
            'Todo se queda en este dispositivo y en tus copias cifradas. Nada aparece en perfiles ni publicaciones, y nada se envía a analíticas ni servicios de IA.',
          ),
          icon: Icons.shield_outlined,
        ),
      ],
    );
  }

  Future<void> _tabNames(BuildContext context, WidgetRef ref) async {
    final s = ref.read(dxSettingsProvider);
    final pages = {
      'overview': tr(context, 'Overview', 'Resumen'),
      'log': tr(context, 'Log Experience', 'Registrar'),
      'timeline': tr(context, 'Timeline', 'Línea de tiempo'),
      'insights': tr(context, 'Insights', 'Patrones'),
      'grounding': tr(context, 'Grounding', 'Anclaje'),
      'settings': tr(context, 'Settings', 'Ajustes'),
    };
    final ctrls = {for (final k in pages.keys) k: TextEditingController(text: s.navLabels[k] ?? '')};
    final ok = await PrismDialog.show<bool>(
      context: context,
      title: tr(context, 'Tab names', 'Nombres de pestañas'),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final e in pages.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: PrismTextField(controller: ctrls[e.key], labelText: e.value, hintText: e.value),
            ),
        ],
      ),
      actions: [
        Builder(
          builder: (ctx) => PrismButton(
            label: tr(ctx, 'Save', 'Guardar'),
            tone: PrismButtonTone.filled,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ),
      ],
    );
    if (ok == true) {
      await ref.read(dxActionsProvider).saveSettings({
        'nav': {
          for (final e in ctrls.entries)
            if (e.value.text.trim().isNotEmpty) e.key: e.value.text.trim(),
        },
      });
    }
  }

  Future<void> _contacts(BuildContext context, WidgetRef ref) => PrismSheet.show<void>(
    context: context,
    title: tr(context, 'Trusted contacts', 'Contactos de confianza'),
    subtitle: tr(
      context,
      'Shortcuts only. Prism never contacts anyone for you.',
      'Solo atajos. Prism nunca contacta a nadie por ti.',
    ),
    builder: (ctx) => Consumer(
      builder: (ctx, ref, _) {
        final s = ref.watch(dxSettingsProvider);
        final all = ref.watch(contactsProvider).value ?? const <Contact>[];
        if (all.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: DxHint(
              tr(ctx, 'Add contacts in the Contacts section first.', 'Primero añade contactos en Contactos.'),
            ),
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final c in all)
              PrismSwitchRow(
                title: c.displayName,
                value: s.trustedContacts.contains(c.id),
                onChanged: (v) {
                  final l = [...s.trustedContacts];
                  v ? l.add(c.id) : l.remove(c.id);
                  ref.read(dxActionsProvider).saveSettings({'contacts': l});
                },
              ),
          ],
        );
      },
    ),
  );

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    var includePrivate = false;
    var includeHidden = false;
    var includeNotes = true;
    final go = await PrismDialog.show<bool>(
      context: context,
      title: tr(context, 'What to include', 'Qué incluir'),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PrismSwitchRow(
              title: tr(ctx, 'Private entries', 'Entradas privadas'),
              value: includePrivate,
              onChanged: (v) => setState(() => includePrivate = v),
            ),
            PrismSwitchRow(
              title: tr(ctx, 'Hidden and archived', 'Ocultas y archivadas'),
              value: includeHidden,
              onChanged: (v) => setState(() => includeHidden = v),
            ),
            PrismSwitchRow(
              title: tr(ctx, 'Notes', 'Notas'),
              value: includeNotes,
              onChanged: (v) => setState(() => includeNotes = v),
            ),
          ],
        ),
      ),
      actions: [
        Builder(
          builder: (ctx) => PrismButton(
            label: tr(ctx, 'Export', 'Exportar'),
            tone: PrismButtonTone.filled,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ),
      ],
    );
    if (go != true || !context.mounted) return;
    final list = [
      for (final e in ref.read(dxAllEntriesProvider))
        if (e.status == 'complete' &&
            (includePrivate || !e.isPrivate) &&
            (includeHidden || (!e.hidden && !e.archived)))
          e,
    ];
    final data = {
      'format': 'prism.dissociation',
      'version': dxSchemaVersion,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'entries': [
        for (final e in list)
          {
            'id': e.id,
            'start': e.start?.toUtc().toIso8601String(),
            'end': e.end?.toUtc().toIso8601String(),
            if (includeNotes) 'note': e.note,
            'private': e.isPrivate,
            'fields': e.f,
          },
      ],
    };
    await dxShareText(context, const JsonEncoder.withIndent('  ').convert(data), subject: 'Prism');
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
  );
}
