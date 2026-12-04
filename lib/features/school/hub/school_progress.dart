import 'package:prism_plurality/features/school/hub/school_classes.dart';
import 'package:prism_plurality/features/school/hub/school_items.dart';
import 'package:prism_plurality/features/school/hub/school_model.dart';
import 'package:prism_plurality/features/school/hub/school_widgets.dart';
import 'package:prism_plurality/features/school/utils/school.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// GPA over archived final grades in [grades] (credit weighted).
(double?, double?) gpaFromGrades(SchoolSettings s, Iterable<TrackerRecord> grades) {
  var pts = 0.0, wpts = 0.0, cr = 0.0;
  for (final g in grades) {
    final p = g.number('percent');
    if (p == null) continue;
    final credits = g.number(SchoolField.credits) ?? 1;
    final base = s.points(p);
    final bonus = switch (g.str('level')) {
      'honors' => s.honorsBonus,
      'ap' || 'ib' || 'dual' => s.apBonus,
      _ => 0.0,
    };
    pts += base * credits;
    wpts += (base + (base > 0 ? bonus : 0)) * credits;
    cr += credits;
  }
  if (cr == 0) return (null, null);
  return (pts / cr, wpts / cr);
}

class ProgressTab extends ConsumerStatefulWidget {
  const ProgressTab({super.key});
  @override
  ConsumerState<ProgressTab> createState() => _ProgressTabState();
}

class _ProgressTabState extends ConsumerState<ProgressTab> {
  /// What-if letter per class id (grade points).
  final Map<String, double> _gpaWhatIf = {};

  Future<void> _editScale(SchoolSettings s) async {
    final rows = [
      for (final b in s.gradeScale)
        [TextEditingController(text: b.letter), TextEditingController(text: fmtNumber(b.min)), TextEditingController(text: fmtNumber(b.points))],
    ];
    final honors = TextEditingController(text: fmtNumber(s.honorsBonus));
    final ap = TextEditingController(text: fmtNumber(s.apBonus));
    var saved = false, reset = false;
    await PrismSheet.show(
      context: context,
      title: tr(context, 'Grading scale', 'Escala de notas'),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      for (final (i, r) in rows.indexed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              Expanded(child: PrismTextField(controller: r[0], labelText: tr(ctx, 'Letter', 'Letra'))),
                              const SizedBox(width: 6),
                              Expanded(child: PrismTextField(controller: r[1], labelText: tr(ctx, 'From %', 'Desde %'), keyboardType: const TextInputType.numberWithOptions(decimal: true))),
                              const SizedBox(width: 6),
                              Expanded(child: PrismTextField(controller: r[2], labelText: tr(ctx, 'Points', 'Puntos'), keyboardType: const TextInputType.numberWithOptions(decimal: true))),
                              IconButton(tooltip: tr(ctx, 'Remove', 'Quitar'), icon: Icon(AppIcons.close, size: 18), onPressed: () => set(() => rows.removeAt(i))),
                            ],
                          ),
                        ),
                      Row(
                        children: [
                          Expanded(child: PrismTextField(controller: honors, labelText: tr(ctx, 'Honors bonus', 'Bonus honores'), keyboardType: const TextInputType.numberWithOptions(decimal: true))),
                          const SizedBox(width: 8),
                          Expanded(child: PrismTextField(controller: ap, labelText: tr(ctx, 'AP / IB / dual bonus', 'Bonus AP / IB / doble'), keyboardType: const TextInputType.numberWithOptions(decimal: true))),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  PrismButton(label: tr(ctx, 'Add band', 'Añadir tramo'), icon: AppIcons.add, density: PrismControlDensity.compact, onPressed: () => set(() => rows.add([TextEditingController(), TextEditingController(), TextEditingController()]))),
                  const SizedBox(width: 6),
                  PrismButton(
                    label: tr(ctx, 'Default', 'Por defecto'),
                    density: PrismControlDensity.compact,
                    onPressed: () {
                      reset = true;
                      saved = true;
                      Navigator.of(ctx).pop();
                    },
                  ),
                  const Spacer(),
                  PrismButton(
                    label: tr(ctx, 'Save', 'Guardar'),
                    tone: PrismButtonTone.filled,
                    onPressed: () {
                      saved = true;
                      Navigator.of(ctx).pop();
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    double? n(TextEditingController c) => double.tryParse(c.text.trim().replaceAll(',', '.'));
    final bands = [
      for (final r in rows)
        if (r[0].text.trim().isNotEmpty && n(r[1]) != null && n(r[2]) != null) GradeBand(r[0].text.trim(), n(r[1])!, n(r[2])!).toJson(),
    ];
    final hb = n(honors), ab = n(ap);
    for (final r in rows) {
      for (final c in r) {
        c.dispose();
      }
    }
    honors.dispose();
    ap.dispose();
    if (!saved) return;
    await ref.read(schoolActionsProvider).saveSettings({
      'scale': reset || bands.isEmpty ? null : bands,
      'honorsBonus': reset ? null : hb,
      'apBonus': reset ? null : ab,
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final d = ref.watch(schoolDataProvider);
    final s = ref.watch(schoolSettingsProvider);
    final allGrades = ref.watch(trackerKindProvider(TrackerKind.schoolGrade)).value ?? const <TrackerRecord>[];
    final (uw, w) = gpaPair(d, s);
    final (earned, inProgress) = creditTotals(d, allGrades: allGrades);
    final required = s.creditsRequired;
    final current = [for (final c in d.classes) if (!c.flag('finished')) c];
    final terms = <String, List<TrackerRecord>>{};
    for (final g in allGrades) {
      terms.putIfAbsent(g.str('term') ?? tr(context, 'Unsorted', 'Sin periodo'), () => []).add(g);
    }
    final termOrder = terms.keys.toList()
      ..sort((a, b) {
        DateTime last(String k) => terms[k]!.map((g) => g.occurredAt ?? g.createdAt).reduce((x, y) => x.isAfter(y) ? x : y);
        return last(b).compareTo(last(a));
      });
    final (cumU, cumW) = gpaFromGrades(s, allGrades);

    // GPA what-if: replace chosen classes' points.
    double? whatIfGpa() {
      if (_gpaWhatIf.isEmpty) return null;
      var pts = 0.0, cr = 0.0;
      for (final c in current) {
        final p = classGrade(c, d.assignmentsOf(c.id));
        final points = _gpaWhatIf[c.id] ?? (p == null ? null : s.points(p));
        if (points == null) continue;
        final credits = c.number(SchoolField.credits) ?? 1;
        pts += points * credits;
        cr += credits;
      }
      return cr == 0 ? null : pts / cr;
    }

    final wi = whatIfGpa();
    final letters = {for (final b in s.gradeScale) b.letter: b.points};

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 12, 16, NavBarInset.of(context) + 24),
      children: [
        SchoolPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SchoolHeader(tr(context, 'GPA', 'Promedio'), icon: PhosphorIcons.graduationCap(), action: tr(context, 'Scale', 'Escala'), onAction: () => _editScale(s)),
              if (uw == null && cumU == null)
                Text(tr(context, 'Your GPA appears once a class has graded work.', 'Tu promedio aparece cuando una clase tenga trabajos calificados.'), style: theme.textTheme.bodySmall)
              else
                Wrap(
                  spacing: 24,
                  runSpacing: 12,
                  children: [
                    if (uw != null) _Big(tr(context, 'This term', 'Este periodo'), uw.toStringAsFixed(2), w != null && (w - uw).abs() > 0.004 ? tr(context, 'weighted ${w.toStringAsFixed(2)}', 'ponderado ${w.toStringAsFixed(2)}') : null),
                    if (cumU != null) _Big(tr(context, 'Cumulative', 'Acumulado'), cumU.toStringAsFixed(2), cumW != null && (cumW - cumU).abs() > 0.004 ? tr(context, 'weighted ${cumW.toStringAsFixed(2)}', 'ponderado ${cumW.toStringAsFixed(2)}') : null),
                  ],
                ),
            ],
          ),
        ),
        if (current.isNotEmpty)
          SchoolPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SchoolHeader(tr(context, 'Class grades', 'Notas por clase'), icon: PhosphorIcons.chartBar()),
                for (final c in current)
                  () {
                    final p = classGrade(c, d.assignmentsOf(c.id));
                    final color = recordColor(c);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: InkWell(
                        onTap: () => openClass(context, c.id),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(child: Text(c.title, style: theme.textTheme.bodyMedium)),
                                Text(p == null ? '—' : '${p.toStringAsFixed(1)}% · ${s.letter(p)}', style: theme.textTheme.labelLarge),
                              ],
                            ),
                            const SizedBox(height: 4),
                            SchoolBar(value: p == null ? 0 : (p / 100).clamp(0, 1), color: color),
                          ],
                        ),
                      ),
                    );
                  }(),
              ],
            ),
          ),
        if (current.isNotEmpty)
          SchoolPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SchoolHeader(tr(context, 'GPA what-if', 'Promedio hipotético'), icon: PhosphorIcons.calculator()),
                Text(tr(context, 'Pick the grade you might finish with in each class. Nothing is saved.', 'Elige la nota con la que podrías terminar cada clase. No se guarda nada.'), style: theme.textTheme.bodySmall),
                const SizedBox(height: 8),
                for (final c in current)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.title, style: theme.textTheme.labelLarge),
                        const SizedBox(height: 4),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final e in letters.entries)
                                Padding(
                                  padding: const EdgeInsets.only(right: 4),
                                  child: PrismChip(
                                    label: e.key,
                                    selected: _gpaWhatIf[c.id] == e.value,
                                    onTap: () => setState(() => _gpaWhatIf[c.id] == e.value ? _gpaWhatIf.remove(c.id) : _gpaWhatIf[c.id] = e.value),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                if (wi != null)
                  Row(
                    children: [
                      Expanded(child: Text(tr(context, 'Projected GPA: ${wi.toStringAsFixed(2)}', 'Promedio proyectado: ${wi.toStringAsFixed(2)}'), style: theme.textTheme.titleSmall)),
                      PrismButton(label: tr(context, 'Reset', 'Reiniciar'), density: PrismControlDensity.compact, onPressed: () => setState(_gpaWhatIf.clear)),
                    ],
                  ),
              ],
            ),
          ),
        SchoolPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SchoolHeader(
                tr(context, 'Graduation credits', 'Créditos para graduarse'),
                icon: PhosphorIcons.flagCheckered(),
                action: required == null ? tr(context, 'Set goal', 'Fijar meta') : tr(context, 'Edit', 'Editar'),
                onAction: () async {
                  final v = await askText(context, title: tr(context, 'Credits required', 'Créditos necesarios'), initial: required == null ? '' : fmtNumber(required), keyboard: const TextInputType.numberWithOptions(decimal: true));
                  if (v == null) return;
                  await ref.read(schoolActionsProvider).saveSettings({'creditsRequired': double.tryParse(v.replaceAll(',', '.'))});
                },
              ),
              Text(
                [
                  tr(context, '${fmtNumber(earned)} earned', '${fmtNumber(earned)} obtenidos'),
                  tr(context, '${fmtNumber(inProgress)} in progress', '${fmtNumber(inProgress)} en curso'),
                  if (required != null) tr(context, '${fmtNumber(required)} needed', '${fmtNumber(required)} necesarios'),
                ].join(' · '),
                style: theme.textTheme.bodyMedium,
              ),
              if (required != null && required > 0) ...[
                const SizedBox(height: 6),
                SchoolBar(value: (earned / required).clamp(0, 1)),
              ],
              const SizedBox(height: 12),
              SchoolItemList(
                type: 'requirement',
                title: tr(context, 'Requirements', 'Requisitos'),
                style: ActListStyle.progress,
                emptyText: tr(context, 'e.g. 4 years of English, community service, state test', 'p. ej. 4 años de inglés, servicio comunitario, examen estatal'),
              ),
            ],
          ),
        ),
        SchoolPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SchoolHeader(tr(context, 'Grade history & semesters', 'Historial y periodos'), icon: PhosphorIcons.clockCounterClockwise()),
              if (allGrades.isEmpty)
                Text(tr(context, 'Archive a final grade from a class page at the end of a term to build your history.', 'Archiva una nota final desde la página de una clase al terminar un periodo.'), style: theme.textTheme.bodySmall),
              for (final t in termOrder) ...[
                () {
                  final (tu, tw) = gpaFromGrades(s, terms[t]!);
                  return Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 4),
                    child: Row(
                      children: [
                        Expanded(child: Text(t, style: theme.textTheme.titleSmall)),
                        if (tu != null) Text(tw != null && (tw - tu).abs() > 0.004 ? '${tu.toStringAsFixed(2)} / ${tw.toStringAsFixed(2)}' : tu.toStringAsFixed(2), style: theme.textTheme.labelLarge),
                      ],
                    ),
                  );
                }(),
                for (final g in terms[t]!)
                  PrismListRow(
                    dense: true,
                    padding: EdgeInsets.zero,
                    title: Text(g.title),
                    subtitle: Text([
                      if (g.number(SchoolField.credits) != null) tr(context, '${fmtNumber(g.number(SchoolField.credits)!)} cr', '${fmtNumber(g.number(SchoolField.credits)!)} cr'),
                      ?g.str('level'),
                    ].join(' · ')),
                    trailing: Text(g.number('percent') == null ? (g.str('letter') ?? '—') : '${g.str('letter') ?? s.letter(g.number('percent')!)} · ${g.number('percent')!.toStringAsFixed(1)}%'),
                    onTap: () async {
                      final ok = await confirmSchool(context, tr(context, 'Remove “${g.title}” from your history?', '¿Quitar “${g.title}” del historial?'), confirm: tr(context, 'Remove', 'Quitar'));
                      if (ok) await ref.read(trackerNotifierProvider.notifier).delete(g.id);
                    },
                  ),
              ],
            ],
          ),
        ),
        SchoolPanel(
          child: SchoolItemList(type: 'reportCard', title: tr(context, 'Report card archive', 'Archivo de boletines'), style: ActListStyle.media, withDate: true),
        ),
        SchoolPanel(
          child: SchoolItemList(type: 'achievement', title: tr(context, 'Honor roll & achievements', 'Cuadro de honor y logros'), withDate: true),
        ),
        SchoolPanel(
          child: SchoolItemList(
            type: 'college',
            title: tr(context, 'College prep & applications', 'Preparación y solicitudes universitarias'),
            withDate: true,
            withUrl: true,
            statuses: const [
              ('researching', 'Researching', 'Investigando'),
              ('applying', 'Applying', 'Solicitando'),
              ('submitted', 'Submitted', 'Enviada'),
              ('accepted', 'Accepted', 'Aceptada'),
              ('waitlisted', 'Waitlisted', 'En espera'),
              ('declined', 'Not this time', 'Esta vez no'),
            ],
            emptyText: tr(context, 'Schools, scholarships, test dates, essays…', 'Universidades, becas, exámenes, ensayos…'),
          ),
        ),
      ],
    );
  }
}

class _Big extends StatelessWidget {
  const _Big(this.label, this.value, this.sub);
  final String label;
  final String value;
  final String? sub;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.labelMedium),
        Text(value, style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800, color: theme.colorScheme.primary)),
        if (sub != null) Text(sub!, style: theme.textTheme.bodySmall),
      ],
    );
  }
}
