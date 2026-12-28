import 'package:intl/intl.dart';

import 'package:prism_plurality/features/settings/views/feature_data_screen.dart';
import 'package:prism_plurality/features/work/center/work_calc.dart';
import 'package:prism_plurality/features/work/center/work_data.dart';
import 'package:prism_plurality/features/work/center/work_paydays.dart';
import 'package:prism_plurality/features/work/center/work_widgets.dart';
import 'package:prism_plurality/features/work/utils/money.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

String _tabLabel(BuildContext context, String t) => switch (t) {
  'overview' => tr(context, 'Overview', 'Resumen'),
  'shifts' => tr(context, 'Shifts', 'Turnos'),
  'earnings' => tr(context, 'Earnings', 'Ganancias'),
  'schedule' => tr(context, 'Schedule', 'Horario'),
  _ => tr(context, 'Goals', 'Metas'),
};

String _sectionLabel(BuildContext context, String s) => switch (s) {
  'job' => tr(context, 'Job card', 'Tarjeta del trabajo'),
  'range' => tr(context, 'Date range buttons', 'Botones de periodo'),
  'earnings' => tr(context, 'Earnings overview', 'Resumen de ganancias'),
  'predictor' => tr(context, 'Earnings predictor', 'Predictor'),
  'quick' => tr(context, 'Quick actions', 'Accesos rápidos'),
  _ => tr(context, 'Shift history', 'Historial de turnos'),
};

class WorkSettingsPage extends ConsumerWidget {
  const WorkSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final s = ref.watch(workSettingsProvider);
    final a = ref.read(workActionsProvider);
    void set(Map<String, Object?> c) => a.saveSettings(c);
    final order = s.tabOrder;
    final trash = ref.watch(workTrashProvider);
    final monday = weekStart(DateTime(2024, 1, 3), DateTime.monday);
    Widget group(String title, List<Widget> children) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: WorkPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        group(tr(context, 'Calculations', 'Cálculos'), [
          PrismSelect<int>(
            value: s.firstWeekday,
            labelText: tr(context, 'Week starts on', 'La semana empieza el'),
            items: [
              for (var d = 1; d <= 7; d++)
                PrismSelectItem(value: d, label: DateFormat.EEEE().format(addDays(monday, d - 1))),
            ],
            onChanged: (v) => set({'firstDay': v}),
          ),
          const SizedBox(height: 10),
          PrismSelect<String>(
            value: commonCurrencies.contains(s.currency) ? s.currency : 'USD',
            labelText: tr(context, 'Currency for totals', 'Moneda de los totales'),
            items: [for (final c in commonCurrencies) PrismSelectItem(value: c, label: c)],
            onChanged: (v) => set({'currency': v}),
          ),
          PrismSwitchRow(
            title: tr(context, 'Breaks paid by default', 'Descansos pagados por defecto'),
            value: s.defaultBreakPaid,
            onChanged: (v) => set({'breakPaid': v}),
          ),
          PrismSwitchRow(
            title: tr(
              context,
              'Count approved paid time off in projections',
              'Contar ausencias pagadas en proyecciones',
            ),
            value: s.ptoInEstimates,
            onChanged: (v) => set({'ptoEst': v}),
          ),
        ]),
        group(tr(context, 'Display', 'Visualización'), [
          PrismSwitchRow(
            title: tr(context, '24-hour time', 'Formato 24 horas'),
            value: s.time24,
            onChanged: (v) => set({'time24': v}),
          ),
          PrismSwitchRow(
            title: tr(context, 'Show seconds in totals', 'Mostrar segundos'),
            value: s.showSeconds,
            onChanged: (v) => set({'secs': v}),
          ),
          PrismSelect<String>(
            value: WorkRange.values.map((r) => r.name).contains(s.defaultRange.name)
                ? s.defaultRange.name
                : 'month',
            labelText: tr(context, 'Default range on Overview', 'Periodo por defecto'),
            items: [
              PrismSelectItem(value: 'today', label: tr(context, 'Today', 'Hoy')),
              PrismSelectItem(value: 'week', label: tr(context, 'This week', 'Esta semana')),
              PrismSelectItem(value: 'month', label: tr(context, 'This month', 'Este mes')),
            ],
            onChanged: (v) => set({'range': v}),
          ),
          const SizedBox(height: 10),
          PrismSelect<String>(
            value: s.defaultTab,
            labelText: tr(context, 'Open Work on', 'Abrir Trabajo en'),
            items: [for (final t in workTabs) PrismSelectItem(value: t, label: _tabLabel(context, t))],
            onChanged: (v) => set({'tab': v}),
          ),
        ]),
        group(tr(context, 'Tabs', 'Pestañas'), [
          for (final (i, t) in order.indexed)
            Row(
              children: [
                Expanded(child: Text(_tabLabel(context, t))),
                PrismIconButton(
                  icon: Icons.arrow_upward,
                  tooltip: tr(context, 'Move up', 'Subir'),
                  enabled: !(i == 0),
                  onPressed: () => set({
                    'tabs': [...order]
                      ..removeAt(i)
                      ..insert(i - 1, t),
                  }),
                ),
                PrismIconButton(
                  icon: Icons.arrow_downward,
                  tooltip: tr(context, 'Move down', 'Bajar'),
                  enabled: !(i == order.length - 1),
                  onPressed: () => set({
                    'tabs': [...order]
                      ..removeAt(i)
                      ..insert(i + 1, t),
                  }),
                ),
                Switch(
                  value: t == 'overview' || !s.hiddenTabs.contains(t),
                  onChanged: t == 'overview'
                      ? null
                      : (v) => set({
                          'hideTabs': v ? (s.hiddenTabs..remove(t)).toList() : [...s.hiddenTabs, t],
                        }),
                ),
              ],
            ),
        ]),
        group(tr(context, 'Overview sections', 'Secciones del resumen'), [
          for (final sec in overviewSections)
            PrismSwitchRow(
              title: _sectionLabel(context, sec),
              value: !s.hiddenSections.contains(sec),
              onChanged: (v) => set({
                'hideSections': v ? (s.hiddenSections..remove(sec)).toList() : [...s.hiddenSections, sec],
              }),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: PrismButton(
              label: tr(context, 'Restore default layout', 'Restaurar diseño por defecto'),
              icon: Icons.restart_alt,
              density: PrismControlDensity.compact,
              onPressed: () =>
                  set({'tabs': null, 'hideTabs': null, 'hideSections': null, 'tab': null, 'range': null}),
            ),
          ),
        ]),
        group(tr(context, 'Taxes', 'Impuestos'), [const WorkTaxForm()]),
        group(tr(context, 'Plurality', 'Pluralidad'), [
          PrismSwitchRow(
            title: tr(
              context,
              'Credit the current fronter when clocking in',
              'Asignar a quien esté al frente al entrar',
            ),
            subtitle: tr(
              context,
              'A shift is always one record, however many headmates were there.',
              'Un turno es siempre un solo registro.',
            ),
            value: s.autoFronter,
            onChanged: (v) => set({'autoFronter': v}),
          ),
        ]),
        group(tr(context, 'Connections', 'Conexiones'), [
          PrismSwitchRow(
            title: tr(context, 'Show scheduled shifts in Calendar', 'Mostrar turnos en Calendario'),
            value: s.calendarSync,
            onChanged: (v) => set({'calendar': v}),
          ),
          PrismSwitchRow(
            title: tr(context, 'Offer to add paychecks to Finance', 'Ofrecer añadir nóminas a Finanzas'),
            subtitle: tr(
              context,
              'Only received pay is added; predictions never touch balances.',
              'Solo lo cobrado; las predicciones no cambian saldos.',
            ),
            value: s.financeSync,
            onChanged: (v) => set({'finance': v}),
          ),
        ]),
        group(tr(context, 'Reminders', 'Recordatorios'), [
          PrismSelect<int?>(
            value: s.remindBeforeMin,
            labelText: tr(context, 'Before a scheduled shift', 'Antes de un turno'),
            items: [
              PrismSelectItem(value: null, label: tr(context, 'Off', 'No')),
              for (final m in const [15, 30, 60, 120])
                PrismSelectItem(value: m, label: m >= 60 ? '${m ~/ 60} h' : '$m min'),
            ],
            onChanged: (v) => set({'rB': v}),
          ),
          PrismSwitchRow(
            title: tr(context, 'If I forget to clock in', 'Si olvido entrar'),
            value: s.remindForgotIn,
            onChanged: (v) => set({'rIn': v}),
          ),
          PrismSwitchRow(
            title: tr(context, 'If a shift runs very long', 'Si un turno se alarga mucho'),
            subtitle: tr(context, 'After ${s.forgotOutHours} hours', 'Tras ${s.forgotOutHours} horas'),
            value: s.remindForgotOut,
            onChanged: (v) => set({'rOut': v}),
          ),
          PrismSelect<int?>(
            value: s.breakReminderMin,
            labelText: tr(context, 'Break reminder after', 'Recordar descanso tras'),
            items: [
              PrismSelectItem(value: null, label: tr(context, 'Off', 'No')),
              for (final m in const [120, 180, 240, 300]) PrismSelectItem(value: m, label: '${m ~/ 60} h'),
            ],
            onChanged: (v) => set({'rBrk': v}),
          ),
          PrismSwitchRow(
            title: tr(context, 'Payday', 'Día de cobro'),
            value: s.remindPayday,
            onChanged: (v) => set({'rPay': v}),
          ),
          PrismSwitchRow(
            title: tr(context, 'Goal milestones', 'Hitos de metas'),
            value: s.remindGoals,
            onChanged: (v) => set({'rGoal': v}),
          ),
          PrismSwitchRow(
            title: tr(context, 'Upcoming time off', 'Próximas ausencias'),
            value: s.remindTimeOff,
            onChanged: (v) => set({'rOff': v}),
          ),
          PrismSwitchRow(
            title: tr(context, 'Ongoing notification while on shift', 'Notificación fija durante el turno'),
            value: s.ongoingNotification,
            onChanged: (v) => set({'ongoing': v}),
          ),
        ]),
        group(tr(context, 'Recently deleted', 'Borrados recientemente'), [
          if (trash.isEmpty)
            Text(tr(context, 'Nothing here.', 'Nada aquí.'), style: theme.textTheme.bodySmall),
          for (final t in trash)
            PrismListRow(
              title: Text(t.title.isEmpty ? tr(context, 'Shift', 'Turno') : t.title),
              subtitle: Text(DateFormat.yMMMd().add_jm().format(t.createdAt)),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PrismIconButton(
                    icon: Icons.restore,
                    tooltip: tr(context, 'Restore', 'Restaurar'),
                    onPressed: () => a.restore(t),
                  ),
                  PrismIconButton(
                    icon: Icons.delete_forever_outlined,
                    tooltip: tr(context, 'Delete forever', 'Borrar para siempre'),
                    onPressed: () async {
                      final ok = await PrismDialog.confirm(
                        context: context,
                        title: tr(context, 'Delete forever?', '¿Borrar para siempre?'),
                        message: tr(context, 'This can’t be undone.', 'No se puede deshacer.'),
                        confirmLabel: tr(context, 'Delete', 'Borrar'),
                        destructive: true,
                      );
                      if (ok) await a.purge(t);
                    },
                  ),
                ],
              ),
            ),
        ]),
        group(tr(context, 'Data', 'Datos'), [
          PrismListRow(
            leading: const Icon(Icons.storage_outlined),
            title: Text(tr(context, 'Backup, export and reset', 'Copia, exportación y reinicio')),
            showChevron: true,
            onTap: () => openFeatureData(context, 'work'),
          ),
        ]),
      ],
    );
  }
}
