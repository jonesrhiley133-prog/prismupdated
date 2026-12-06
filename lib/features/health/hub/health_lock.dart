import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import 'package:prism_plurality/features/health/health_widgets.dart';
import 'package:prism_plurality/features/health/hub/health_hub_data.dart';
import 'package:prism_plurality/features/settings/providers/pin_lock_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

/// Shown instead of Health while its lock is on: the app PIN or biometrics.
class HealthLockGate extends ConsumerStatefulWidget {
  const HealthLockGate({super.key, required this.onUnlocked, required this.showBack});
  final VoidCallback onUnlocked;
  final bool showBack;
  @override
  ConsumerState<HealthLockGate> createState() => _HealthLockGateState();
}

class _HealthLockGateState extends ConsumerState<HealthLockGate> {
  final _pin = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    if (_busy) return;
    setState(() => _busy = true);
    final svc = ref.read(pinLockServiceProvider);
    final hasPin = await svc.isPinSet();
    final ok = !hasPin || await svc.verifyStoredPin(_pin.text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      widget.onUnlocked();
    } else {
      setState(() => _error = healthEs(context) ? 'Ese PIN no coincide.' : 'That PIN doesn’t match.');
    }
  }

  Future<void> _bio() async {
    final svc = ref.read(pinLockServiceProvider);
    if (await svc.isBiometricAvailable() && await svc.authenticateBiometric()) widget.onUnlocked();
  }

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    return Column(
      children: [
        HubHeader(title: es ? 'Salud' : 'Health', onBack: widget.showBack ? () => Navigator.of(context).maybePop() : null),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(PhosphorIcons.lockSimple(), size: 40, color: theme.colorScheme.primary),
                    const SizedBox(height: 12),
                    Text(es ? 'Salud está bloqueada' : 'Health is locked', textAlign: TextAlign.center, style: theme.textTheme.titleLarge),
                    const SizedBox(height: 16),
                    PrismTextField(
                      controller: _pin,
                      labelText: es ? 'PIN de la app' : 'App PIN',
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      errorText: _error,
                      onSubmitted: (_) => _check(),
                      autofocus: true,
                    ),
                    const SizedBox(height: 12),
                    PrismButton(label: es ? 'Desbloquear' : 'Unlock', tone: PrismButtonTone.filled, isLoading: _busy, onPressed: _check),
                    const SizedBox(height: 8),
                    PrismButton(label: es ? 'Usar biometría' : 'Use biometrics', icon: PhosphorIcons.fingerprint(), onPressed: _bio),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Lock, private notifications, reminders and where Health shows up.
Future<void> showHealthPrivacySettings(BuildContext context) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => Consumer(
    builder: (ctx, ref, _) {
      final es = healthEs(ctx);
      final theme = Theme.of(ctx);
      final s = ref.watch(healthSettingsProvider);
      final act = ref.read(healthHubActionsProvider);
      return SafeArea(
        child: ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Text(es ? 'Privacidad y avisos' : 'Privacy & notifications', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            HealthFormLabel(es ? 'Privacidad' : 'Privacy'),
            PrismSwitchRow(
              icon: PhosphorIcons.lockSimple(),
              title: es ? 'Bloquear Salud' : 'Lock Health',
              subtitle: es ? 'Pide el PIN de la app o biometría al abrir' : 'Ask for the app PIN or biometrics on opening',
              value: s.lock,
              onChanged: (v) => act.updateSettings({'lock': v}),
            ),
            PrismSwitchRow(
              icon: PhosphorIcons.eyeSlash(),
              title: es ? 'Avisos discretos' : 'Private notifications',
              subtitle: es ? 'Sin nombres de medicamentos ni detalles' : 'No medication names or details',
              value: s.privateNotifications,
              onChanged: (v) => act.updateSettings({'privateNotify': v}),
            ),
            Text(
              es
                  ? 'Cada registro tiene su propia visibilidad (privado para quien lo escribe o compartido con el sistema). Los medicamentos y citas se comparten con todo el sistema porque el cuerpo es compartido.'
                  : 'Each entry has its own visibility (private to its author, or shared with the system). Medications and appointments are shared with the whole system because the body is shared.',
              style: theme.textTheme.bodySmall,
            ),
            HealthFormLabel(es ? 'Recordatorios' : 'Reminders'),
            PrismSwitchRow(icon: PhosphorIcons.pill(), title: es ? 'Dosis' : 'Doses', value: s.medReminders, onChanged: (v) => act.updateSettings({'medReminders': v})),
            PrismSwitchRow(icon: PhosphorIcons.calendarPlus(), title: es ? 'Citas' : 'Appointments', value: s.apptReminders, onChanged: (v) => act.updateSettings({'apptReminders': v})),
            PrismSwitchRow(icon: PhosphorIcons.package(), title: es ? 'Reposiciones' : 'Refills', value: s.refillReminders, onChanged: (v) => act.updateSettings({'refillReminders': v})),
            HealthFormLabel(es ? 'Posponer' : 'Snooze'),
            Wrap(
              spacing: 6,
              children: [for (final m in const [5, 10, 15, 30, 60]) PrismChip(label: '$m min', selected: s.snoozeMinutes == m, onTap: () => act.updateSettings({'snooze': m}))],
            ),
            HealthFormLabel(es ? 'Integraciones' : 'Integrations'),
            PrismSwitchRow(icon: PhosphorIcons.calendarBlank(), title: es ? 'Mostrar citas en el Calendario' : 'Show appointments in Calendar', value: s.calendar, onChanged: (v) => act.updateSettings({'calendar': v})),
          ],
        ),
      );
    },
  ),
);
