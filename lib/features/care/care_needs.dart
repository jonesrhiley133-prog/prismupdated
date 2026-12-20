import 'package:intl/intl.dart';

import 'package:prism_plurality/features/care/care_data.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

String needLabel(BuildContext c, String n) => switch (n) {
  NeedItem.ate => tr(c, 'Eaten', 'Comido'),
  NeedItem.water => tr(c, 'Had water', 'Bebido agua'),
  NeedItem.meds => tr(c, 'Taken meds', 'Tomado la medicación'),
  NeedItem.moved => tr(c, 'Moved a bit', 'Movido un poco'),
  NeedItem.outside => tr(c, 'Been outside', 'Salido fuera'),
  NeedItem.talked => tr(c, 'Talked to someone', 'Hablado con alguien'),
  NeedItem.rested => tr(c, 'Rested', 'Descansado'),
  NeedItem.washed => tr(c, 'Washed', 'Aseado'),
  NeedItem.toilet => tr(c, 'Used the toilet', 'Ido al baño'),
  _ => n,
};

/// What to try when a need hasn't been met yet.
String needNudge(BuildContext c, String n) => switch (n) {
  NeedItem.ate => tr(c, 'Something small counts: toast, fruit, a snack bar.', 'Algo pequeño cuenta: una tostada, fruta, una barrita.'),
  NeedItem.water => tr(c, 'A glass of water now.', 'Un vaso de agua ahora.'),
  NeedItem.meds => tr(c, 'Check the medication log before taking anything.', 'Mira el registro de medicación antes de tomar nada.'),
  NeedItem.moved => tr(c, 'Stretch, or walk to the window and back.', 'Estírate o camina hasta la ventana y vuelve.'),
  NeedItem.outside => tr(c, 'A minute at the door or window counts.', 'Un minuto en la puerta o la ventana cuenta.'),
  NeedItem.talked => tr(c, 'A message to someone safe is enough.', 'Basta con un mensaje a alguien de confianza.'),
  NeedItem.rested => tr(c, 'Sit or lie down for five minutes.', 'Siéntate o túmbate cinco minutos.'),
  NeedItem.washed => tr(c, 'Wash your face or brush your teeth.', 'Lávate la cara o los dientes.'),
  NeedItem.toilet => tr(c, 'Go now, even if you don’t feel you need to.', 'Ve ahora, aunque no sientas que lo necesitas.'),
  _ => '',
};

IconData needIcon(String n) => switch (n) {
  NeedItem.ate => PhosphorIcons.forkKnife(),
  NeedItem.water => PhosphorIcons.drop(),
  NeedItem.meds => PhosphorIcons.pill(),
  NeedItem.moved => PhosphorIcons.personSimpleWalk(),
  NeedItem.outside => PhosphorIcons.tree(),
  NeedItem.talked => PhosphorIcons.chatsCircle(),
  NeedItem.rested => PhosphorIcons.bed(),
  NeedItem.washed => PhosphorIcons.shower(),
  NeedItem.toilet => PhosphorIcons.toilet(),
  _ => PhosphorIcons.checkCircle(),
};

/// The quick "have you…" check-in.
Future<void> showNeedsCheck(BuildContext context) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _NeedsSheet(scroll: scroll),
);

class _NeedsSheet extends ConsumerStatefulWidget {
  const _NeedsSheet({required this.scroll});
  final ScrollController scroll;
  @override
  ConsumerState<_NeedsSheet> createState() => _NeedsSheetState();
}

class _NeedsSheetState extends ConsumerState<_NeedsSheet> {
  final _answers = <String, bool>{};
  bool _saved = false;

  Future<void> _save() async {
    final items = ref.read(careSettingsProvider).needs;
    await ref.read(trackerNotifierProvider.notifier).create(
      kind: CareKind.needs,
      memberId: ref.read(currentFronterProvider).value?.id,
      occurredAt: DateTime.now(),
      fields: {
        'done': [for (final n in items) if (_answers[n] == true) n],
        'notYet': [for (final n in items) if (_answers[n] == false) n],
      },
      isPrivate: true,
    );
    if (mounted) setState(() => _saved = true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final items = ref.watch(careSettingsProvider).needs;
    final notYet = [for (final n in items) if (_answers[n] == false) n];
    return SafeArea(
      child: Column(
        children: [
          PrismSheetTopBar(title: tr(context, 'Basic needs', 'Necesidades básicas')),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  controller: widget.scroll,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                  children: [
                    Text(
                      _saved
                          ? (notYet.isEmpty ? tr(context, 'All covered. Nice work looking after the body.', 'Todo cubierto. Buen trabajo cuidando el cuerpo.') : tr(context, 'One small thing at a time:', 'Una cosa pequeña cada vez:'))
                          : tr(context, 'Since you woke up or came to front, have you…', 'Desde que despertaste o llegaste al frente, ¿has…'),
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    if (!_saved)
                      for (final n in items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: HubInset(
                            child: Row(
                              children: [
                                Icon(needIcon(n), size: 20, color: cs.primary),
                                const SizedBox(width: 12),
                                Expanded(child: Text(needLabel(context, n), style: theme.textTheme.bodyLarge)),
                                PrismChip(label: tr(context, 'Yes', 'Sí'), selected: _answers[n] == true, onTap: () => setState(() => _answers[n] = true)),
                                const SizedBox(width: 6),
                                PrismChip(
                                  label: tr(context, 'Not yet', 'Aún no'),
                                  selected: _answers[n] == false,
                                  selectedColor: cs.tertiary,
                                  onTap: () => setState(() => _answers[n] = false),
                                ),
                              ],
                            ),
                          ),
                        )
                    else
                      for (final n in notYet)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: HubInset(
                            child: Row(
                              children: [
                                HubIconBadge(needIcon(n), size: 36, color: cs.tertiary),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(needLabel(context, n), style: theme.textTheme.titleSmall),
                                      Text(needNudge(context, n), style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    const SizedBox(height: 12),
                    PrismButton(
                      label: _saved ? tr(context, 'Done', 'Hecho') : tr(context, 'Save', 'Guardar'),
                      icon: _saved ? null : AppIcons.check,
                      tone: PrismButtonTone.filled,
                      expanded: true,
                      enabled: _saved || _answers.isNotEmpty,
                      onPressed: () => _saved ? Navigator.of(context).pop() : _save(),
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

/// Needs history and which items to ask about.
class NeedsView extends ConsumerWidget {
  const NeedsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final checks = ref.watch(needsChecksProvider);
    final s = ref.watch(careSettingsProvider);
    final names = ref.watch(memberNameMapProvider);
    final df = DateFormat.MMMEd(context.dateLocale).add_jm();
    final since = DateTime.now().subtract(const Duration(days: 14));
    final missed = <String, int>{};
    for (final c in checks.where((c) => c.at.isAfter(since))) {
      for (final n in c.notYet) {
        missed[n] = (missed[n] ?? 0) + 1;
      }
    }
    final top = (missed.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(context, 'A ten-second check for the body. Handy right after a switch, when the new fronter may not know what the body has had.', 'Un repaso de diez segundos para el cuerpo. Útil justo después de un cambio, cuando quien llega puede no saber qué ha tenido el cuerpo.'),
          style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        PrismButton(
          label: tr(context, 'Check in now', 'Repasar ahora'),
          icon: PhosphorIcons.checkCircle(),
          tone: PrismButtonTone.filled,
          expanded: true,
          onPressed: () => showNeedsCheck(context),
        ),
        if (top.isNotEmpty) ...[
          const SizedBox(height: 12),
          HubCard(
            title: tr(context, 'Most often “not yet” (2 weeks)', 'Más veces “aún no” (2 semanas)'),
            icon: PhosphorIcons.chartBar(),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final e in top) HubPill('${needLabel(context, e.key)} · ${e.value}', icon: needIcon(e.key), color: cs.tertiary)],
            ),
          ),
        ],
        const SizedBox(height: 12),
        HubCard(
          title: tr(context, 'Ask about', 'Preguntar por'),
          icon: PhosphorIcons.listChecks(),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final n in NeedItem.values)
                PrismChip(
                  label: needLabel(context, n),
                  avatar: Icon(needIcon(n), size: 15),
                  selected: s.needs.contains(n),
                  onTap: () {
                    final next = {...s.needs};
                    if (next.contains(n)) {
                      if (next.length == 1) return;
                      next.remove(n);
                    } else {
                      next.add(n);
                    }
                    saveCareSettings(ref, {'needs': [for (final x in NeedItem.values) if (next.contains(x)) x]});
                  },
                ),
            ],
          ),
        ),
        if (checks.isNotEmpty) ...[
          const SizedBox(height: 12),
          HubCard(
            title: tr(context, 'Recent', 'Recientes'),
            icon: PhosphorIcons.clockCounterClockwise(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final c in checks.take(8))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: HubInset(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(child: Text(df.format(c.at), style: theme.textTheme.labelLarge)),
                              if (names[c.memberId] case final n?) Text(n, style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              for (final n in c.done) Icon(needIcon(n), size: 16, color: cs.primary),
                              for (final n in c.notYet) Icon(needIcon(n), size: 16, color: cs.tertiary.withValues(alpha: 0.55)),
                            ],
                          ),
                        ],
                      ),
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
