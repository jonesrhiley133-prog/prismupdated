// Nourish settings: every option in one place — tabs, Today layout, logging
// forms and fields, hydration, nutrition display (and gentle mode),
// body-wide needs, Finances behaviour, pantry, privacy.
import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:prism_plurality/core/services/local_notification_service.dart';
import 'package:prism_plurality/features/finance/providers/finance_providers.dart';
import 'package:prism_plurality/features/finance/utils/finance.dart';
import 'package:prism_plurality/features/finance/views/finance_labels.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_catalog.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_data.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_finance.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_widgets.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/notify.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Pantry reminders: one gentle note the morning before an item's expiry
/// date, and one for items running low. Only what's switched on is kept.
Future<void> nrSchedulePantryReminders(WidgetRef ref) async {
  if (kIsWeb) return;
  final LocalNotificationService svc;
  try {
    svc = ref.read(localNotificationServiceProvider);
    await svc.cancelRange(PrismNotify.nourishBase, PrismNotify.range);
  } catch (_) {
    return;
  }
  final s = ref.read(nrSettingsProvider);
  final pantry = ref.read(nrPantryProvider);
  final now = DateTime.now();
  final shots = <PrismOneShot>[];
  if (s.expiryReminders) {
    for (final p in pantry) {
      final ex = DateTime.tryParse(p.str('expires') ?? '');
      if (ex == null) continue;
      final at = DateTime(ex.year, ex.month, ex.day - 1, 9);
      if (at.isAfter(now)) {
        shots.add(PrismOneShot(at: at, title: 'Pantry', body: '${p.title} is best used by tomorrow.'));
      }
    }
  }
  if (s.lowStockReminders) {
    final low = [
      for (final p in pantry)
        if (nrLowStock(p)) p.title,
    ];
    if (low.isNotEmpty) {
      final at = DateTime(now.year, now.month, now.day + (now.hour >= 10 ? 1 : 0), 10);
      shots.add(PrismOneShot(at: at, title: 'Pantry', body: 'Running low: ${low.take(4).join(', ')}'));
    }
  }
  shots.sort((a, b) => a.at.compareTo(b.at));
  final details = PrismNotify.details('prism_nourish', 'Nourish reminders');
  var i = 0;
  for (final x in shots.take(PrismNotify.maxOneShots)) {
    try {
      await svc.scheduleOneShot(
        id: PrismNotify.nourishBase + i++,
        title: x.title,
        body: x.body,
        scheduledFor: x.at,
        details: details,
      );
    } catch (_) {
      return;
    }
  }
}

Future<void> showNrSettings(BuildContext context) => PrismSheet.showFullScreen(
  context: context,
  builder: (ctx, scroll) => _NrSettingsSheet(scroll: scroll),
);

class _NrSettingsSheet extends ConsumerStatefulWidget {
  const _NrSettingsSheet({required this.scroll});
  final ScrollController scroll;
  @override
  ConsumerState<_NrSettingsSheet> createState() => _NrSettingsSheetState();
}

class _NrSettingsSheetState extends ConsumerState<_NrSettingsSheet> {
  String _open = 'layout';

  Future<void> _set(Map<String, Object?> m) => nrSaveSettings(ref, m);

  Widget _group(String id, IconData icon, String title, List<Widget> children) {
    final open = _open == id;
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PrismSurface(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: () => setState(() => _open = open ? '' : id),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Icon(icon, color: t.colorScheme.primary, size: 20),
                    const SizedBox(width: 10),
                    Expanded(child: Text(title, style: t.textTheme.titleSmall)),
                    AnimatedRotation(
                      turns: open ? 0.5 : 0,
                      duration: const Duration(milliseconds: 180),
                      child: const Icon(Icons.expand_more),
                    ),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              alignment: Alignment.topCenter,
              child: open
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }

  Widget _switch(String title, bool value, String key, {String? subtitle, Future<void> Function()? after}) =>
      PrismSwitchRow(
        title: title,
        subtitle: subtitle,
        value: value,
        padding: const EdgeInsets.symmetric(vertical: 6),
        onChanged: (v) async {
          await _set({key: v});
          if (after != null) await after();
        },
      );

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(nrSettingsProvider);
    final t = Theme.of(context);
    final forms = [...nrBuiltInForms(context), ...s.customForms];
    return ListView(
      controller: widget.scroll,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      children: [
        PrismSheetTopBar(title: nrL(context, 'Nourish settings', 'Ajustes de Nourish')),
        const SizedBox(height: 8),
        _group(
          'layout',
          Icons.dashboard_customize_outlined,
          nrL(context, 'Tabs and Today page', 'Pestañas y Hoy'),
          [
            TrackerLabel(
              nrL(context, 'Tabs (drag to reorder, tap the eye to hide)', 'Pestañas (arrastra para ordenar)'),
            ),
            NrOrderEditor(
              items: {for (final (k, _, en, es) in nrTabs) k: nrL(context, en, es)},
              order: s.tabOrder,
              hidden: s.hiddenTabs,
              locked: const {'today'},
              onChanged: (o, h) => _set({'tabs': o, 'hiddenTabs': h.toList()}),
            ),
            TrackerLabel(nrL(context, 'Today layout', 'Diseño de Hoy')),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (k, icon, en, es) in nrLayouts)
                  PrismChip(
                    avatar: Icon(icon, size: 15),
                    label: nrL(context, en, es),
                    selected: s.layout == k,
                    onTap: () => _set({'layout': k}),
                  ),
              ],
            ),
            TrackerLabel(nrL(context, 'Today sections', 'Secciones de Hoy')),
            NrOrderEditor(
              items: {for (final (k, en, es) in nrTodaySections) k: nrL(context, en, es)},
              order: s.sectionOrder,
              hidden: s.hiddenSections.difference({if (!s.spending) 'spending', if (!s.journal) 'journal'}),
              onChanged: (o, h) => _set({'sections': o, 'hiddenSections': h.toList()}),
            ),
            TrackerLabel(nrL(context, 'Quick actions', 'Acciones rápidas')),
            NrOrderEditor(
              items: {for (final (k, _, en, es) in nrQuickActions) k: nrL(context, en, es)},
              order: [
                ...s.quick,
                for (final q in nrQuickActions)
                  if (!s.quick.contains(q.$1)) q.$1,
              ],
              hidden: {
                for (final q in nrQuickActions)
                  if (!s.quick.contains(q.$1)) q.$1,
              },
              onChanged: (o, h) => _set({
                'quick': [
                  for (final k in o)
                    if (!h.contains(k)) k,
                ],
              }),
            ),
            _switch(
              nrL(
                context,
                'Show the current fronter’s logs first',
                'Mostrar primero los registros de quien está al frente',
              ),
              s.filterToFronter,
              'filterToFronter',
              subtitle: nrL(
                context,
                'Today and Meals start filtered to the primary fronter.',
                'Hoy y Comidas empiezan filtrados a quien está al frente.',
              ),
            ),
          ],
        ),
        _group('logging', Icons.edit_note, nrL(context, 'Logging', 'Registro'), [
          TrackerLabel(nrL(context, 'Default form', 'Formulario por defecto')),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final f in forms)
                PrismChip(
                  label: f.name,
                  selected: s.defaultForm == f.id,
                  onTap: () => _set({'defaultForm': f.id}),
                ),
            ],
          ),
          TrackerLabel(nrL(context, 'Your forms', 'Tus formularios')),
          for (final f in s.customForms)
            PrismListRow(
              dense: true,
              title: Text(f.name),
              subtitle: Text(
                nrL(
                  context,
                  '${f.fields.length + f.custom.length} fields',
                  '${f.fields.length + f.custom.length} campos',
                ),
              ),
              onTap: () => _editForm(f),
              trailing: PrismIconButton(
                icon: Icons.delete_outline,
                tooltip: nrL(context, 'Remove', 'Quitar'),
                onPressed: () => _set({
                  'forms': [
                    for (final x in s.customForms)
                      if (x.id != f.id) x.toJson(),
                  ],
                }),
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _editForm(null),
              icon: const Icon(Icons.add),
              label: Text(nrL(context, 'New form', 'Nuevo formulario')),
            ),
          ),
          TrackerLabel(nrL(context, 'Custom fields', 'Campos personalizados')),
          for (final f in s.customFields)
            PrismListRow(
              dense: true,
              title: Text(f.label),
              subtitle: Text(
                _fieldTypeName(f.type) + (f.options.isEmpty ? '' : ' · ${f.options.join(', ')}'),
              ),
              trailing: PrismIconButton(
                icon: Icons.delete_outline,
                tooltip: nrL(context, 'Remove', 'Quitar'),
                onPressed: () => _set({
                  'fields': [
                    for (final x in s.customFields)
                      if (x.id != f.id) x.toJson(),
                  ],
                }),
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _addField,
              icon: const Icon(Icons.add),
              label: Text(nrL(context, 'New field', 'Nuevo campo')),
            ),
          ),
          TrackerLabel(nrL(context, 'Meal categories', 'Categorías de comida')),
          const _CategoryEditor(),
          TrackerLabel(nrL(context, 'Serving units', 'Unidades de ración')),
          _ListEditor(
            values: s.customUnits,
            hint: nrL(context, 'e.g. scoop, slice', 'p. ej. cucharón, rebanada'),
            onChanged: (v) => _set({'units': v}),
          ),
        ]),
        _group('hydration', Icons.water_drop_outlined, nrL(context, 'Hydration', 'Hidratación'), [
          TrackerLabel(nrL(context, 'Volume unit', 'Unidad de volumen')),
          PrismSegmentedControl<String>(
            segments: const [
              PrismSegment(value: 'ml', label: 'ml'),
              PrismSegment(value: 'oz', label: 'oz'),
              PrismSegment(value: 'cups', label: 'cups'),
            ],
            selected: s.volumeUnit,
            onChanged: (v) => _set({'unit': v}),
          ),
          const SizedBox(height: 8),
          _GoalField(settings: s, onChanged: (ml) => _set({'goalMl': ml})),
          Text(
            nrL(
              context,
              'Optional. Shown as a reference line only — never as a target to hit.',
              'Opcional. Solo se muestra como referencia, nunca como meta.',
            ),
            style: t.textTheme.bodySmall,
          ),
          _switch(
            nrL(context, 'Show hydration history', 'Mostrar historial de hidratación'),
            s.hydrationHistory,
            'hydrationHistory',
          ),
          _switch(
            nrL(context, 'Gentle drink reminders', 'Recordatorios suaves para beber'),
            s.remindersOn,
            'reminders',
          ),
          if (s.remindersOn) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                PrismButton(
                  icon: Icons.wb_sunny_outlined,
                  label: nrL(context, 'From ${_hm(s.reminderStart)}', 'Desde ${_hm(s.reminderStart)}'),
                  onPressed: () => _pickMinutes(s.reminderStart, 'remStart'),
                ),
                PrismButton(
                  icon: Icons.nightlight_outlined,
                  label: nrL(context, 'Until ${_hm(s.reminderEnd)}', 'Hasta ${_hm(s.reminderEnd)}'),
                  onPressed: () => _pickMinutes(s.reminderEnd, 'remEnd'),
                ),
              ],
            ),
            TrackerLabel(nrL(context, 'Every', 'Cada')),
            Wrap(
              spacing: 6,
              children: [
                for (final m in const [60, 90, 120, 180, 240])
                  PrismChip(
                    label: m % 60 == 0 ? '${m ~/ 60} h' : '${m / 60} h',
                    selected: s.reminderEvery == m,
                    onTap: () => _set({'remEvery': m}),
                  ),
              ],
            ),
          ],
        ]),
        _group('nutrition', Icons.science_outlined, nrL(context, 'Nutrition display', 'Nutrición'), [
          _switch(
            nrL(context, 'Show nutrition fields', 'Mostrar campos de nutrición'),
            s.showNutrition,
            'showNutrition',
            subtitle: nrL(
              context,
              'Turn off to hide nutrition everywhere in Nourish.',
              'Desactívalo para ocultar la nutrición en todo Nourish.',
            ),
          ),
          _switch(
            nrL(context, 'Gentle mode', 'Modo suave'),
            s.gentle,
            'gentle',
            subtitle: nrL(
              context,
              'Focus on variety, hydration and enjoyment. Hides energy figures and nutrient totals. Recommended for younger users.',
              'Se centra en variedad, hidratación y disfrute. Oculta energía y totales. Recomendado para jóvenes.',
            ),
          ),
          if (s.showNutrition && !s.gentle) ...[
            _switch(nrL(context, 'Show energy (kcal)', 'Mostrar energía (kcal)'), s.showEnergy, 'showEnergy'),
            TrackerLabel(nrL(context, 'Nutrients to show', 'Nutrientes a mostrar')),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (k, en, es, _) in nrNutrients)
                  if (k != 'kcal')
                    PrismChip(
                      label: nrL(context, en, es),
                      selected: s.metrics.contains(k),
                      onTap: () => _set({
                        'metrics': s.metrics.contains(k)
                            ? [
                                for (final x in s.metrics)
                                  if (x != k) x,
                              ]
                            : [...s.metrics, k],
                      }),
                    ),
              ],
            ),
          ],
          TrackerLabel(nrL(context, 'About nutrients', 'Sobre los nutrientes')),
          for (final e in nrNutrientInfo.entries)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 8),
              title: Text(
                nrNutrients.where((n) => n.$1 == e.key).map((n) => nrL(context, n.$2, n.$3)).firstOrNull ??
                    e.key,
              ),
              children: [Text(nrL(context, e.value.$1, e.value.$2), style: t.textTheme.bodySmall)],
            ),
          Text(
            nrL(
              context,
              'General information, not medical advice.',
              'Información general, no consejo médico.',
            ),
            style: t.textTheme.bodySmall,
          ),
        ]),
        _group(
          'body',
          Icons.health_and_safety_outlined,
          nrL(context, 'Body-wide needs', 'Necesidades del cuerpo'),
          [
            Text(
              nrL(
                context,
                'These apply to everyone sharing the body, separate from each headmate’s preferences. Logs and templates are flagged when they match.',
                'Se aplican a todos los que comparten el cuerpo, aparte de las preferencias de cada integrante.',
              ),
              style: t.textTheme.bodySmall,
            ),
            TrackerLabel(nrL(context, 'Allergies', 'Alergias')),
            NrTagPicker(
              options: nrAllergens,
              selected: s.bodyAllergies.toSet(),
              onChanged: (v) => _set({'bodyAllergies': v.toList()}),
            ),
            TrackerLabel(nrL(context, 'Medical or required diets', 'Dietas médicas o necesarias')),
            NrTagPicker(
              options: nrDietTags,
              selected: s.medicalDiet.toSet(),
              onChanged: (v) => _set({'restrictions': v.toList()}),
            ),
            TrackerLabel(nrL(context, 'Sensitivities', 'Sensibilidades')),
            _ListEditor(
              values: s.sensitivities,
              hint: nrL(context, 'e.g. spicy, carbonation', 'p. ej. picante, gas'),
              onChanged: (v) => _set({'sensitivities': v}),
            ),
          ],
        ),
        _group('finance', Icons.account_balance_wallet_outlined, nrL(context, 'Finances', 'Finanzas'), [
          const _FinanceSettings(),
        ]),
        _group('pantry', Icons.kitchen_outlined, nrL(context, 'Pantry and shopping', 'Despensa y compras'), [
          _switch(
            nrL(
              context,
              'Use up pantry items when logging a recipe',
              'Descontar de la despensa al registrar una receta',
            ),
            s.pantryDeduct,
            'pantryDeduct',
          ),
          _switch(
            nrL(context, 'Expiry reminders', 'Recordatorios de caducidad'),
            s.expiryReminders,
            'expiryReminders',
            after: () => nrSchedulePantryReminders(ref),
          ),
          _switch(
            nrL(context, 'Low-stock reminders', 'Recordatorios de poco stock'),
            s.lowStockReminders,
            'lowStock',
            after: () => nrSchedulePantryReminders(ref),
          ),
          TrackerLabel(nrL(context, 'Your storage places', 'Tus lugares')),
          _ListEditor(
            values: s.customStorage,
            hint: nrL(context, 'e.g. garage freezer', 'p. ej. congelador del garaje'),
            onChanged: (v) => _set({'storages': v}),
          ),
        ]),
        _group('privacy', Icons.lock_outline, nrL(context, 'Privacy and display', 'Privacidad y vista'), [
          _switch(
            nrL(context, 'Online food lookup', 'Búsqueda de alimentos en línea'),
            s.onlineLookup,
            'onlineLookup',
            subtitle: nrL(
              context,
              'Searches and barcode lookups are sent to Open Food Facts. Nothing else about you is shared. Off by default.',
              'Las búsquedas y códigos se envían a Open Food Facts. No se comparte nada más. Desactivado por defecto.',
            ),
          ),
          _switch(nrL(context, 'Hide prices', 'Ocultar precios'), s.hidePrices, 'hidePrices'),
          _switch(nrL(context, 'Food spending summaries', 'Resúmenes de gasto'), s.spending, 'spending'),
          _switch(nrL(context, 'Food journal', 'Diario de comida'), s.journal, 'journal'),
        ]),
      ],
    );
  }

  String _hm(int m) => nrTime(context, DateTime(2000, 1, 1, m ~/ 60, m % 60));

  Future<void> _pickMinutes(int current, String key) async {
    final tm = await showPrismTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (tm != null) await _set({key: tm.hour * 60 + tm.minute});
  }

  String _fieldTypeName(String type) => switch (type) {
    'number' => nrL(context, 'Number', 'Número'),
    'scale' => nrL(context, 'Scale 1–5', 'Escala 1–5'),
    'choice' => nrL(context, 'Choice', 'Opciones'),
    'toggle' => nrL(context, 'Yes / no', 'Sí / no'),
    _ => nrL(context, 'Text', 'Texto'),
  };

  Future<void> _addField() async {
    final label = TextEditingController();
    final options = TextEditingController();
    var type = 'text';
    final ok = await PrismDialog.show<bool>(
      context: context,
      title: nrL(context, 'New field', 'Nuevo campo'),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PrismTextField(controller: label, labelText: nrL(context, 'Label', 'Nombre'), autofocus: true),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final k in const ['text', 'number', 'scale', 'choice', 'toggle'])
                  PrismChip(label: _fieldTypeName(k), selected: type == k, onTap: () => set(() => type = k)),
              ],
            ),
            if (type == 'choice') ...[
              const SizedBox(height: 8),
              PrismTextField(
                controller: options,
                labelText: nrL(context, 'Options, separated by commas', 'Opciones, separadas por comas'),
              ),
            ],
          ],
        ),
      ),
      actions: [
        Builder(
          builder: (c) => PrismButton(
            label: nrL(context, 'Add', 'Añadir'),
            tone: PrismButtonTone.filled,
            onPressed: () => Navigator.of(c).pop(true),
          ),
        ),
      ],
    );
    final l = label.text.trim();
    final opts = [
      for (final o in options.text.split(','))
        if (o.trim().isNotEmpty) o.trim(),
    ];
    label.dispose();
    options.dispose();
    if (ok != true || l.isEmpty) return;
    final s = ref.read(nrSettingsProvider);
    final f = NrCustomField('f${DateTime.now().microsecondsSinceEpoch}', l, type, options: opts);
    await _set({
      'fields': [for (final x in s.customFields) x.toJson(), f.toJson()],
    });
  }

  Future<void> _editForm(NrForm? f) => PrismSheet.show(
    context: context,
    title: f == null ? nrL(context, 'New form', 'Nuevo formulario') : f.name,
    builder: (ctx) => _FormEditor(form: f),
  );
}

class _FormEditor extends ConsumerStatefulWidget {
  const _FormEditor({this.form});
  final NrForm? form;
  @override
  ConsumerState<_FormEditor> createState() => _FormEditorState();
}

class _FormEditorState extends ConsumerState<_FormEditor> {
  late final _name = TextEditingController(text: widget.form?.name);
  late Set<String> _fields = {
    ...?widget.form?.fields,
    if (widget.form == null) ...['cat', 'time', 'who'],
  };
  late final Set<String> _custom = {...?widget.form?.custom};

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(nrSettingsProvider);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrismTextField(
          controller: _name,
          labelText: nrL(context, 'Form name', 'Nombre'),
          onChanged: (_) => setState(() {}),
        ),
        TrackerLabel(nrL(context, 'Fields', 'Campos')),
        NrTagPicker(options: nrLogFields, selected: _fields, onChanged: (v) => setState(() => _fields = v)),
        if (s.customFields.isNotEmpty) ...[
          TrackerLabel(nrL(context, 'Your fields', 'Tus campos')),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final f in s.customFields)
                PrismChip(
                  label: f.label,
                  selected: _custom.contains(f.id),
                  onTap: () =>
                      setState(() => _custom.contains(f.id) ? _custom.remove(f.id) : _custom.add(f.id)),
                ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        PrismButton(
          label: nrL(context, 'Save form', 'Guardar'),
          tone: PrismButtonTone.filled,
          onPressed: () async {
            final name = _name.text.trim();
            if (name.isEmpty) return;
            final f = NrForm(widget.form?.id ?? 'form${DateTime.now().microsecondsSinceEpoch}', name, [
              for (final x in nrLogFields)
                if (_fields.contains(x.$1)) x.$1,
            ], custom: _custom.toList());
            await nrSaveSettings(ref, {
              'forms': [
                for (final x in s.customForms)
                  if (x.id != f.id) x.toJson(),
                f.toJson(),
              ],
            });
            if (context.mounted) Navigator.of(context).pop();
          },
        ),
      ],
    );
  }
}

/// Simple editable list of short strings (chips with remove + add field).
class _ListEditor extends StatefulWidget {
  const _ListEditor({required this.values, required this.onChanged, required this.hint});
  final List<String> values;
  final ValueChanged<List<String>> onChanged;
  final String hint;
  @override
  State<_ListEditor> createState() => _ListEditorState();
}

class _ListEditorState extends State<_ListEditor> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _add() {
    final v = _c.text.trim();
    if (v.isEmpty || widget.values.contains(v)) return;
    widget.onChanged([...widget.values, v]);
    _c.clear();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (widget.values.isNotEmpty)
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final v in widget.values)
              InputChip(
                label: Text(v),
                onDeleted: () => widget.onChanged([
                  for (final x in widget.values)
                    if (x != v) x,
                ]),
              ),
          ],
        ),
      const SizedBox(height: 6),
      Row(
        children: [
          Expanded(
            child: PrismTextField(controller: _c, hintText: widget.hint, onSubmitted: (_) => _add()),
          ),
          PrismIconButton(icon: Icons.add, tooltip: nrL(context, 'Add', 'Añadir'), onPressed: _add),
        ],
      ),
    ],
  );
}

class _GoalField extends StatefulWidget {
  const _GoalField({required this.settings, required this.onChanged});
  final NrSettings settings;
  final ValueChanged<int?> onChanged;
  @override
  State<_GoalField> createState() => _GoalFieldState();
}

class _GoalFieldState extends State<_GoalField> {
  late final _c = TextEditingController(text: _text());

  String _text() {
    final g = widget.settings.goalMl;
    if (g == null) return '';
    return switch (widget.settings.volumeUnit) {
      'oz' => (g / 29.5735).toStringAsFixed(0),
      'cups' => (g / 240).toStringAsFixed(1),
      _ => '$g',
    };
  }

  @override
  void didUpdateWidget(covariant _GoalField old) {
    super.didUpdateWidget(old);
    if (old.settings.volumeUnit != widget.settings.volumeUnit) _c.text = _text();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PrismTextField(
    controller: _c,
    labelText: nrL(
      context,
      'Daily reference (${widget.settings.volumeUnit})',
      'Referencia diaria (${widget.settings.volumeUnit})',
    ),
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    onChanged: (v) {
      final d = double.tryParse(v.replaceAll(',', '.'));
      widget.onChanged(d == null || d <= 0 ? null : nrToMl(d, widget.settings.volumeUnit));
    },
  );
}

class _CategoryEditor extends ConsumerWidget {
  const _CategoryEditor();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cats = ref.watch(nrMealCatsProvider(Localizations.localeOf(context).languageCode));
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final c in cats)
          c.record == null
              ? PrismChip(avatar: Icon(c.icon, size: 15), label: c.name, selected: false, onTap: null)
              : InputChip(
                  avatar: Icon(c.icon, size: 15),
                  label: Text(c.name),
                  onDeleted: () => ref.read(trackerNotifierProvider.notifier).delete(c.record!.id),
                ),
        PrismChip(
          avatar: const Icon(Icons.add, size: 16),
          label: nrL(context, 'Add', 'Añadir'),
          selected: false,
          onTap: () async {
            final c = TextEditingController();
            final ok = await PrismDialog.show<bool>(
              context: context,
              title: nrL(context, 'Meal category', 'Categoría'),
              builder: (_) => PrismTextField(
                controller: c,
                autofocus: true,
                hintText: nrL(context, 'e.g. Second breakfast', 'p. ej. Merienda'),
              ),
              actions: [
                Builder(
                  builder: (b) => PrismButton(
                    label: 'OK',
                    tone: PrismButtonTone.filled,
                    onPressed: () => Navigator.of(b).pop(true),
                  ),
                ),
              ],
            );
            final v = c.text.trim();
            c.dispose();
            if (ok == true && v.isNotEmpty) {
              await ref.read(trackerNotifierProvider.notifier).create(kind: NrKind.category, title: v);
            }
          },
        ),
      ],
    );
  }
}

class _FinanceSettings extends ConsumerStatefulWidget {
  const _FinanceSettings();
  @override
  ConsumerState<_FinanceSettings> createState() => _FinanceSettingsState();
}

class _FinanceSettingsState extends ConsumerState<_FinanceSettings> {
  bool _checking = false;

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(nrSettingsProvider);
    final fs = ref.watch(financeSettingsProvider);
    final accounts = nrPayAccounts(ref.watch(financeAccountsProvider));
    final t = Theme.of(context);
    final cats = [
      ...expenseCategories,
      for (final c in fs.categories)
        if (!c.income && !expenseCategories.contains(c.key)) c.key,
    ];
    Future<void> set(Map<String, Object?> m) => nrSaveSettings(ref, m);
    Widget sw(String title, bool v, String k, {String? sub}) => PrismSwitchRow(
      title: title,
      subtitle: sub,
      value: v,
      padding: const EdgeInsets.symmetric(vertical: 6),
      onChanged: (x) => set({k: x}),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          nrL(
            context,
            'Nourish records purchases in Prism’s own Finances ledger. It never makes real payments or contacts your bank.',
            'Nourish registra compras en el libro de Finanzas de Prism. Nunca hace pagos reales ni contacta con tu banco.',
          ),
          style: t.textTheme.bodySmall,
        ),
        TrackerLabel(nrL(context, 'When something has a price', 'Cuando algo tiene precio')),
        PrismSegmentedControl<String>(
          segments: [
            PrismSegment(value: NrFinMode.ask, label: nrL(context, 'Ask', 'Preguntar')),
            PrismSegment(value: NrFinMode.auto, label: nrL(context, 'Record', 'Registrar')),
            PrismSegment(value: NrFinMode.never, label: nrL(context, 'Never', 'Nunca')),
          ],
          selected: s.finMode,
          onChanged: (v) => set({'finMode': v}),
        ),
        const SizedBox(height: 10),
        PrismSelect<String>(
          labelText: nrL(context, 'Default account', 'Cuenta por defecto'),
          value: accounts.any((a) => a.id == s.finAccount) ? s.finAccount : null,
          hintText: nrL(context, 'Choose each time', 'Elegir cada vez'),
          items: [
            for (final a in accounts)
              PrismSelectItem(
                value: a.id,
                label: a.title,
                leading: Icon(finAccountTypeIcon(a.str(FinField.accountType) ?? 'checking'), size: 18),
              ),
          ],
          onChanged: (v) => set({'finAccount': v}),
        ),
        if (accounts.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              nrL(
                context,
                'Add an account in Finances to record purchases.',
                'Añade una cuenta en Finanzas para registrar compras.',
              ),
              style: t.textTheme.bodySmall,
            ),
          ),
        const SizedBox(height: 8),
        PrismSelect<String>(
          labelText: nrL(context, 'Eating-out category', 'Categoría para comer fuera'),
          value: cats.contains(s.finCategory) ? s.finCategory : null,
          items: [
            for (final c in cats)
              PrismSelectItem(
                value: c,
                label: finCategoryLabel(context.l10n, c, settings: fs),
              ),
          ],
          onChanged: (v) => set({'finCategory': v}),
        ),
        const SizedBox(height: 8),
        PrismSelect<String>(
          labelText: nrL(context, 'Grocery category', 'Categoría para el súper'),
          value: cats.contains(s.finGroceryCategory) ? s.finGroceryCategory : null,
          items: [
            for (final c in cats)
              PrismSelectItem(
                value: c,
                label: finCategoryLabel(context.l10n, c, settings: fs),
              ),
          ],
          onChanged: (v) => set({'finGroceryCategory': v}),
        ),
        sw(
          nrL(context, 'Remember the last account used', 'Recordar la última cuenta'),
          s.finRemember,
          'finRemember',
        ),
        sw(nrL(context, 'Ask about tax and tip', 'Preguntar impuestos y propina'), s.finTaxTip, 'finTaxTip'),
        sw(
          nrL(context, 'Ask about delivery fees', 'Preguntar gastos de envío'),
          s.finDelivery,
          'finDelivery',
        ),
        sw(
          nrL(context, 'Record grocery trips', 'Registrar compras del súper'),
          s.finGroceries,
          'finGroceries',
        ),
        sw(nrL(context, 'Record bought drinks', 'Registrar bebidas compradas'), s.finDrinks, 'finDrinks'),
        sw(
          nrL(context, 'Record homemade meals with a cost', 'Registrar comidas caseras con coste'),
          s.finHomemade,
          'finHomemade',
          sub: nrL(
            context,
            'Usually off: ingredients are recorded when you shop.',
            'Normalmente no: los ingredientes se registran al comprar.',
          ),
        ),
        const SizedBox(height: 8),
        PrismButton(
          icon: Icons.sync,
          label: _checking
              ? nrL(context, 'Checking…', 'Comprobando…')
              : nrL(context, 'Check links with Finances', 'Comprobar vínculos con Finanzas'),
          onPressed: () async {
            if (_checking) return;
            setState(() => _checking = true);
            final n = await ref.read(nrLedgerProvider).reconcile();
            if (!context.mounted) return;
            setState(() => _checking = false);
            PrismToast.show(
              context,
              message: n == 0
                  ? nrL(context, 'Everything is in sync.', 'Todo está sincronizado.')
                  : nrL(context, 'Fixed $n link(s).', 'Se corrigieron $n vínculo(s).'),
            );
          },
        ),
      ],
    );
  }
}
