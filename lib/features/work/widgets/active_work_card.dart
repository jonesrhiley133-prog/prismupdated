import 'package:prism_plurality/domain/models/work.dart';
import 'package:prism_plurality/features/work/center/work_data.dart';
import 'package:prism_plurality/features/work/center/work_sheets.dart';
import 'package:prism_plurality/features/work/center/work_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/live_ticker.dart';

/// A running shift with a live timer and estimated earnings (used on Home).
class ActiveWorkCard extends ConsumerWidget {
  const ActiveWorkCard({super.key, required this.session, required this.job, this.compact = false});

  final WorkSession session;
  final Job? job;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final profile = ref.watch(jobProfileByIdProvider)[session.jobId];
    final meta = ref.watch(shiftMetaProvider)[session.id];
    final open = meta?.openBreak;
    return PrismSurface(
      padding: EdgeInsets.all(compact ? 12 : 16),
      onTap: () => openWorkShift(context, session),
      child: LiveTicker(
        builder: (context, now) {
          final openUnpaid = open != null && !open.$2 ? now.difference(open.$1).inSeconds : 0;
          final paid = (session.workedAt(now).inSeconds - openUnpaid).clamp(0, 1 << 31);
          final cents = estimateEarningsCents(paid, session.hourlyRateCents) + (meta?.tipsCents ?? 0);
          final h = paid ~/ 3600;
          final m = (paid % 3600) ~/ 60;
          final s = paid % 60;
          return Row(
            children: [
              WorkJobLogo(profile: profile, size: compact ? 36 : 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      job?.name ?? profile?.name ?? tr(context, 'Shift', 'Turno'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}',
                      style: (compact ? theme.textTheme.titleMedium : theme.textTheme.headlineSmall)
                          ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                    ),
                    Text(
                      open != null
                          ? tr(
                              context,
                              'On break · ${workMoney(cents, session.currencyCode)} so far',
                              'En descanso · ${workMoney(cents, session.currencyCode)}',
                            )
                          : tr(
                              context,
                              '${workMoney(cents, session.currencyCode)} estimated so far',
                              '${workMoney(cents, session.currencyCode)} estimado',
                            ),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              PrismButton(
                label: tr(context, 'Clock Out', 'Salir'),
                tone: PrismButtonTone.filled,
                density: PrismControlDensity.compact,
                onPressed: () async {
                  if (open != null) await ref.read(workActionsProvider).endBreak(session);
                  if (context.mounted) await workClockOut(context, ref, session);
                },
              ),
            ],
          );
        },
      ),
    );
  }
}
