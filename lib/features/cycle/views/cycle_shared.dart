import 'package:prism_plurality/shared/theme/prism_shapes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/cycle/providers/cycle_providers.dart';
import 'package:prism_plurality/features/cycle/utils/cycle_advanced.dart';
import 'package:prism_plurality/features/cycle/utils/cycle_stats.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';
import 'package:prism_plurality/features/trackers/widgets/tracker_widgets.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/widgets/prism_button.dart';
import 'package:prism_plurality/shared/widgets/prism_chip.dart';
import 'package:prism_plurality/shared/widgets/prism_segmented_control.dart';
import 'package:prism_plurality/shared/widgets/prism_sheet.dart';
import 'package:prism_plurality/shared/widgets/prism_text_field.dart';

Map<String, String> phaseNames(AppLocalizations l10n) => {
  'menstrual': l10n.cycPhaseMenstrual,
  'follicular': l10n.cycPhaseFollicular,
  'ovulation': l10n.cycPhaseOvulation,
  'luteal': l10n.cycPhaseLuteal,
};

/// Phases in effect: the user's custom ones, else defaults fitted to their
/// averages.
final cyclePhasesProvider = Provider.family<List<CyclePhase>, AppLocalizations>((ref, l10n) {
  final custom = customPhases(ref.watch(trackerKindProvider(TrackerKind.cyclePhase)).value ?? const []);
  if (custom != null) return custom;
  final stats = ref.watch(cycleStatsProvider);
  return defaultPhases(
    averageCycle: stats.averageCycleLength,
    averagePeriod: stats.averagePeriodLength,
    names: phaseNames(l10n),
  );
});

/// User-defined symptom names (keys are the record titles).
final customCycleSymptomsProvider = Provider<List<TrackerRecord>>(
  (ref) => ref.watch(trackerKindProvider(cycleSymptomKind)).value ?? const [],
);

String cycleSymptomLabel(String key) => cycleSymptoms[key] ?? key;

/// Opens the editor for a custom phase (null = add a new one).
Future<void> showCyclePhaseEditor(BuildContext context, TrackerRecord? r) => PrismSheet.show(
  context: context,
  title: r == null ? context.l10n.cycAddPhase : context.l10n.cycEditPhase,
  builder: (_) => _PhaseEditor(record: r),
);

class _PhaseEditor extends ConsumerStatefulWidget {
  const _PhaseEditor({this.record});

  final TrackerRecord? record;

  @override
  ConsumerState<_PhaseEditor> createState() => _PhaseEditorState();
}

class _PhaseEditorState extends ConsumerState<_PhaseEditor> {
  late final _name = TextEditingController(text: widget.record?.title ?? '');
  late final _start = TextEditingController(text: '${widget.record?.integer(CycleField.startDay) ?? 1}');
  late final _end = TextEditingController(text: '${widget.record?.integer(CycleField.endDay) ?? 5}');
  late int _color = widget.record?.integer(CycleField.color) ?? trackerPalette.first;

  @override
  void dispose() {
    _name.dispose();
    _start.dispose();
    _end.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListenableBuilder(
      listenable: Listenable.merge([_name, _start, _end]),
      builder: (context, _) {
        final s = int.tryParse(_start.text.trim()), e = int.tryParse(_end.text.trim());
        final ok = _name.text.trim().isNotEmpty && s != null && e != null && s >= 1 && e >= s && e <= 60;
        final n = ref.read(trackerNotifierProvider.notifier);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PrismTextField(controller: _name, labelText: l10n.cycPhaseName, autofocus: true),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: PrismTextField(
                    controller: _start,
                    labelText: l10n.cycFromDay,
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PrismTextField(
                    controller: _end,
                    labelText: l10n.cycToDay,
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            if (!ok && _name.text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  l10n.cycPhaseInvalid,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final c in trackerPalette)
                  InkResponse(
                    onTap: () => setState(() => _color = c),
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: Color(c),
                        borderRadius: prismRound(context),
                        border: Border.all(width: _color == c ? 3 : 0),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (widget.record != null)
                  PrismButton(
                    label: l10n.trackerDelete,
                    tone: PrismButtonTone.destructive,
                    onPressed: () async {
                      await n.delete(widget.record!.id);
                      if (context.mounted) Navigator.of(context).pop();
                    },
                  ),
                const Spacer(),
                PrismButton(
                  label: l10n.save,
                  tone: PrismButtonTone.filled,
                  enabled: ok,
                  onPressed: () async {
                    final fields = {CycleField.startDay: s, CycleField.endDay: e, CycleField.color: _color};
                    final r = widget.record;
                    if (r == null) {
                      await n.create(kind: TrackerKind.cyclePhase, title: _name.text, fields: fields);
                    } else {
                      await n.save(r.copyWith(title: _name.text.trim()).withFields(fields));
                    }
                    if (context.mounted) Navigator.of(context).pop();
                  },
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// Body signs logged per day (energy, pain, basal temperature, tests …).
class CycleWellnessSection extends ConsumerStatefulWidget {
  const CycleWellnessSection({super.key, required this.day, required this.controller});

  final DateTime day;
  final CycleWellnessController controller;

  @override
  ConsumerState<CycleWellnessSection> createState() => _CycleWellnessSectionState();
}

/// Holds wellness edits until the day sheet saves.
class CycleWellnessController {
  TrackerRecord? existing;
  int? energy, pain, libido;
  String? mucus, ovulationTest, pregnancyTest;
  final bbt = TextEditingController();
  final medication = TextEditingController();

  void load(TrackerRecord? r) {
    existing = r;
    energy = r?.integer(CycleField.energy);
    pain = r?.integer(CycleField.pain);
    libido = r?.integer(CycleField.libido);
    mucus = r?.str(CycleField.mucus);
    ovulationTest = r?.str(CycleField.ovulationTest);
    pregnancyTest = r?.str(CycleField.pregnancyTest);
    bbt.text = r?.number(CycleField.bbt)?.toString() ?? '';
    medication.text = r?.str(CycleField.medication) ?? '';
  }

  double? get bbtValue =>
      bbt.text.trim().isEmpty ? null : double.tryParse(bbt.text.trim().replaceAll(',', '.'));
  bool get valid => bbt.text.trim().isEmpty || (bbtValue != null && bbtValue! > 30 && bbtValue! < 45);

  Map<String, Object?> get fields => {
    CycleField.energy: energy,
    CycleField.pain: pain,
    CycleField.libido: libido,
    CycleField.mucus: mucus,
    CycleField.ovulationTest: ovulationTest,
    CycleField.pregnancyTest: pregnancyTest,
    CycleField.bbt: bbtValue,
    CycleField.medication: medication.text.trim().isEmpty ? null : medication.text.trim(),
  };

  bool get isEmpty => fields.values.every((v) => v == null);

  Future<void> save(TrackerNotifier n, DateTime day) async {
    final key = CycleStats.dateKey(day);
    final e = existing;
    if (isEmpty) {
      if (e != null) await n.delete(e.id);
      return;
    }
    if (e == null) {
      await n.create(kind: TrackerKind.cycleWellness, title: key, occurredAt: day, fields: fields);
    } else {
      await n.save(e.withFields(fields));
    }
  }

  void dispose() {
    bbt.dispose();
    medication.dispose();
  }
}

class _CycleWellnessSectionState extends ConsumerState<CycleWellnessSection> {
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = widget.controller;
    Widget scale(String label, int max, int? v, ValueChanged<int?> set, {int min = 1}) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TrackerLabel(label),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            for (var i = min; i <= max; i++)
              PrismChip(label: '$i', selected: v == i, onTap: () => setState(() => set(v == i ? null : i))),
          ],
        ),
      ],
    );
    Widget choice(String label, List<(String, String)> opts, String? v, ValueChanged<String?> set) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TrackerLabel(label),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (k, t) in opts)
              PrismChip(label: t, selected: v == k, onTap: () => setState(() => set(v == k ? null : k))),
          ],
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        scale(l10n.cycEnergy, 5, c.energy, (v) => c.energy = v),
        scale(l10n.cycPain, 10, c.pain, (v) => c.pain = v, min: 0),
        scale(l10n.cycLibido, 5, c.libido, (v) => c.libido = v),
        choice(
          l10n.cycMucus,
          [
            for (final m in mucusOptions)
              (
                m,
                switch (m) {
                  'dry' => l10n.cycMucusDry,
                  'sticky' => l10n.cycMucusSticky,
                  'creamy' => l10n.cycMucusCreamy,
                  'watery' => l10n.cycMucusWatery,
                  _ => l10n.cycMucusEggwhite,
                },
              ),
          ],
          c.mucus,
          (v) => c.mucus = v,
        ),
        choice(
          l10n.cycOvulationTest,
          [('pos', l10n.cycPositive), ('neg', l10n.cycNegative)],
          c.ovulationTest,
          (v) => c.ovulationTest = v,
        ),
        choice(
          l10n.cycPregnancyTest,
          [('pos', l10n.cycPositive), ('neg', l10n.cycNegative)],
          c.pregnancyTest,
          (v) => c.pregnancyTest = v,
        ),
        const SizedBox(height: 12),
        ListenableBuilder(
          listenable: c.bbt,
          builder: (context, _) => PrismTextField(
            controller: c.bbt,
            labelText: l10n.cycBbt,
            errorText: c.valid ? null : l10n.cycBbtInvalid,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
        ),
        const SizedBox(height: 12),
        PrismTextField(controller: c.medication, labelText: l10n.cycMedication),
      ],
    );
  }
}

/// Segmented helper so the day sheet can switch between flow/symptoms and
/// body signs without growing too tall on phones.
class CycleDaySections extends StatelessWidget {
  const CycleDaySections({super.key, required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => PrismSegmentedControl<int>(
    segments: [
      PrismSegment(value: 0, label: context.l10n.cycFlowAndSymptoms),
      PrismSegment(value: 1, label: context.l10n.cycBodySigns),
    ],
    selected: value,
    onChanged: onChanged,
  );
}
