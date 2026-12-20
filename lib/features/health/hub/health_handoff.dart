import 'package:intl/intl.dart';

import 'package:prism_plurality/features/fronting_stats/fs_data.dart';
import 'package:prism_plurality/features/health/health_model.dart' show healthViewerProvider;
import 'package:prism_plurality/features/health/hub/health_hub_data.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

/// How long after a visit its catch-up is offered.
const handoffDays = 14;

extension ApptHandoffX on Appointment {
  /// Headmates who marked this visit's catch-up as read.
  Set<String> get handoffSeen => {...record.strings('handoffSeen')};

  bool get hasAfterVisit => [visitNotes, discussed, instructions, medChanges, tests, referrals, followUp].any((x) => x != null && x.trim().isNotEmpty);
}

/// Who fronted during [a], from fronting history.
Set<String> appointmentAttendees(Appointment a, FsSource? source) => {
  for (final s in source?.sessions ?? const [])
    if (s.start.isBefore(a.end) && (s.end ?? DateTime.now()).isAfter(a.start)) s.memberId,
};

/// Recent visits the headmate fronting now wasn't at and hasn't caught up on.
final pendingHandoffsProvider = Provider<List<Appointment>>((ref) {
  final viewer = ref.watch(healthViewerProvider);
  if (viewer == null) return const [];
  final source = ref.watch(fsSourceProvider).value;
  final now = DateTime.now();
  return [
    for (final a in ref.watch(appointmentsProvider))
      if (a.status != ApptStatus.cancelled &&
          a.end.isBefore(now) &&
          now.difference(a.end).inDays < handoffDays &&
          a.hasAfterVisit &&
          !a.handoffSeen.contains(viewer) &&
          !appointmentAttendees(a, source).contains(viewer))
        a,
  ]..sort((a, b) => b.start.compareTo(a.start));
});

/// "Catch up on a visit" at the top of Health, for whoever fronts after an
/// appointment they weren't at.
class HealthHandoffBanner extends ConsumerWidget {
  const HealthHandoffBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(pendingHandoffsProvider);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: pending.isEmpty
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: 12),
              child: HubCard(
                title: tr(context, 'Catch up on a visit', 'Ponte al día de una cita'),
                icon: PhosphorIcons.handshake(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      tr(
                        context,
                        'Someone else was at ${pending.length == 1 ? 'this appointment' : 'these appointments'}. Here\'s what was written down.',
                        'Otra parte del sistema fue a ${pending.length == 1 ? 'esta cita' : 'estas citas'}. Esto es lo que se apuntó.',
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 8),
                    for (final a in pending.take(3))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: HubInset(
                          onTap: () => showVisitHandoff(context, a.id),
                          child: Row(
                            children: [
                              HubIconBadge(PhosphorIcons.stethoscope(), size: 38),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(a.title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                                    Text(DateFormat.MMMEd(context.dateLocale).add_jm().format(a.start), style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                                  ],
                                ),
                              ),
                              if (a.medChanges?.trim().isNotEmpty ?? false) ...[
                                HubPill(tr(context, 'Med change', 'Cambio de medicación'), icon: PhosphorIcons.pill()),
                                const SizedBox(width: 6),
                              ],
                              Icon(PhosphorIcons.caretRight(), size: 16),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}

Future<void> showVisitHandoff(BuildContext context, String apptId) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _Handoff(id: apptId, scroll: scroll),
);

class _Handoff extends ConsumerWidget {
  const _Handoff({required this.id, required this.scroll});
  final String id;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final all = ref.watch(appointmentsProvider);
    final a = all.where((x) => x.id == id).firstOrNull;
    if (a == null) return Center(child: Text(tr(context, 'This appointment no longer exists.', 'Esta cita ya no existe.')));
    final names = ref.watch(memberNameMapProvider);
    final viewer = ref.watch(healthViewerProvider);
    final there = [for (final m in appointmentAttendees(a, ref.watch(fsSourceProvider).value)) ?names[m]];
    final caughtUp = [for (final m in a.handoffSeen) ?names[m]];
    final next = [
      for (final x in all)
        if (x.isUpcoming && x.id != a.id) x,
    ];
    final sameProvider = next.where((x) => a.provider != null && x.provider?.toLowerCase() == a.provider!.toLowerCase()).firstOrNull;
    final upNext = sameProvider ?? next.firstOrNull;
    final df = DateFormat.yMMMEd(context.dateLocale).add_jm();

    Widget block(String title, IconData icon, String? text, {bool highlight = false}) {
      if (text == null || text.trim().isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Container(
          decoration: highlight
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: cs.primary.withValues(alpha: 0.6), width: 1.5),
                )
              : null,
          child: HubCard(
            title: title,
            icon: icon,
            child: SelectableText(text.trim(), style: theme.textTheme.bodyLarge),
          ),
        ),
      );
    }

    return SafeArea(
      child: Column(
        children: [
          PrismSheetTopBar(title: tr(context, 'Visit catch-up', 'Resumen de la cita')),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: ListView(
                  controller: scroll,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                  children: [
                    Row(
                      children: [
                        HubIconBadge(PhosphorIcons.stethoscope(), size: 52),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(a.title, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                              Text(
                                [df.format(a.start), ?a.provider].join(' · '),
                                style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        HubPill(
                          there.isEmpty ? tr(context, 'Fronting not logged then', 'No se registró el frente') : tr(context, 'There: ${there.join(', ')}', 'Presente: ${there.join(', ')}'),
                          icon: PhosphorIcons.users(),
                        ),
                        if (caughtUp.isNotEmpty) HubPill(tr(context, 'Caught up: ${caughtUp.join(', ')}', 'Al día: ${caughtUp.join(', ')}'), icon: PhosphorIcons.checks(), color: cs.tertiary),
                      ],
                    ),
                    const SizedBox(height: 14),
                    block(tr(context, 'Medication changes', 'Cambios de medicación'), PhosphorIcons.pill(), a.medChanges, highlight: true),
                    block(tr(context, 'What to do now', 'Qué hacer ahora'), PhosphorIcons.listChecks(), a.instructions, highlight: true),
                    block(tr(context, 'What was discussed', 'Qué se habló'), PhosphorIcons.chatsCircle(), a.discussed),
                    block(tr(context, 'Visit notes', 'Notas de la visita'), PhosphorIcons.notepad(), a.visitNotes),
                    block(tr(context, 'Tests ordered', 'Pruebas'), PhosphorIcons.testTube(), a.tests),
                    block(tr(context, 'Referrals', 'Derivaciones'), PhosphorIcons.arrowSquareOut(), a.referrals),
                    block(tr(context, 'Follow-up', 'Seguimiento'), PhosphorIcons.arrowClockwise(), a.followUp),
                    if (upNext != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: HubCard(
                          title: tr(context, 'Next appointment', 'Próxima cita'),
                          icon: PhosphorIcons.calendarBlank(),
                          child: Text('${upNext.title} · ${df.format(upNext.start)}', style: theme.textTheme.bodyLarge),
                        ),
                      ),
                    const SizedBox(height: 6),
                    if (viewer != null && !a.handoffSeen.contains(viewer))
                      PrismButton(
                        label: tr(context, 'Got it', 'Entendido'),
                        icon: PhosphorIcons.check(),
                        tone: PrismButtonTone.filled,
                        expanded: true,
                        onPressed: () async {
                          await ref.read(healthHubActionsProvider).patch(a.record, {'handoffSeen': [...a.handoffSeen, viewer]});
                          if (context.mounted) Navigator.of(context).pop();
                        },
                      ),
                    const SizedBox(height: 8),
                    Text(
                      tr(
                        context,
                        'Shown to headmates who weren\'t fronting during the visit, for two weeks afterwards. Add or fix notes in the appointment\'s "After visit" tab.',
                        'Se muestra a quienes no estaban al frente en la cita, durante dos semanas. Añade o corrige notas en la pestaña "Después" de la cita.',
                      ),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant),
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
