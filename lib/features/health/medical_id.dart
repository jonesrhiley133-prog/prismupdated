import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:prism_plurality/features/health/health_widgets.dart';
import 'package:prism_plurality/features/health/hub/health_hub_data.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_reveal.dart';

/// Tracker kind for the system's medical ID (one record).
const medicalIdKind = 'health.medicalId';

/// Parts of the card that can be shown from the lock screen.
abstract final class MedIdPart {
  static const name = 'name';
  static const blood = 'blood';
  static const allergies = 'allergies';
  static const conditions = 'conditions';
  static const meds = 'meds';
  static const contacts = 'contacts';
  static const plural = 'plural';
  static const notes = 'notes';
  static const values = [name, blood, allergies, conditions, meds, contacts, plural, notes];
}

String medIdPartLabel(BuildContext context, String p) => switch (p) {
  MedIdPart.name => tr(context, 'Name and date of birth', 'Nombre y fecha de nacimiento'),
  MedIdPart.blood => tr(context, 'Blood type', 'Grupo sanguíneo'),
  MedIdPart.allergies => tr(context, 'Allergies', 'Alergias'),
  MedIdPart.conditions => tr(context, 'Conditions', 'Condiciones'),
  MedIdPart.meds => tr(context, 'Medications', 'Medicamentos'),
  MedIdPart.contacts => tr(context, 'Emergency contacts', 'Contactos de emergencia'),
  MedIdPart.plural => tr(context, 'Note for responders', 'Nota para quien ayude'),
  _ => tr(context, 'Other information', 'Otra información'),
};

typedef MedAllergy = ({String name, String reaction, bool severe});
typedef MedContact = ({String name, String relation, String phone});

class MedicalId {
  const MedicalId(this.record);
  final TrackerRecord record;

  String? get name => record.str('name');
  DateTime? get birthDate => DateTime.tryParse(record.str('dob') ?? '');
  String? get bloodType => record.str('blood');
  List<MedAllergy> get allergies => [
    for (final a in (record.fields['allergies'] as List?) ?? const [])
      if (a is Map && '${a['name'] ?? ''}'.trim().isNotEmpty)
        (name: '${a['name']}'.trim(), reaction: '${a['reaction'] ?? ''}'.trim(), severe: a['severe'] == true),
  ];
  List<String> get conditions => record.strings('conditions');
  List<String> get extraMeds => record.strings('meds');

  /// Adds the saved active conditions and medications from Health.
  bool get useSavedConditions => record.fields['useConditions'] != false;
  bool get useSavedMeds => record.fields['useMeds'] != false;
  List<MedContact> get contacts => [
    for (final c in (record.fields['contacts'] as List?) ?? const [])
      if (c is Map && '${c['phone'] ?? ''}'.trim().isNotEmpty)
        (name: '${c['name'] ?? ''}'.trim(), relation: '${c['relation'] ?? ''}'.trim(), phone: '${c['phone']}'.trim()),
  ];
  String? get pluralNote => record.str('plural');
  String? get communication => record.str('comms');
  String? get notes => record.body?.trim().isEmpty ?? true ? null : record.body!.trim();

  bool get onLockScreen => record.fields['lock'] == true;
  Set<String> get lockParts => {...record.strings('lockParts')};
}

final medicalIdProvider = Provider<MedicalId?>((ref) {
  final rs = ref.watch(trackerKindProvider(medicalIdKind)).value ?? const <TrackerRecord>[];
  return rs.isEmpty ? null : MedicalId(rs.first);
});

/// Opens the medical ID. From the lock screen only the parts chosen for it
/// show, and nothing can be edited.
Future<void> openMedicalId(BuildContext context, {bool lockScreen = false}) =>
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => MedicalIdScreen(lockScreen: lockScreen)),
    );

/// The record version last refreshed, so the copy is saved once per change.
String? _lastSync;

String _dial(String phone) => phone.replaceAll(RegExp(r'[^0-9+*#]'), '');

class MedicalIdScreen extends ConsumerWidget {
  const MedicalIdScreen({super.key, this.lockScreen = false});
  final bool lockScreen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final id = ref.watch(medicalIdProvider);
    final shown = id == null ? const <String>{} : (lockScreen ? (id.onLockScreen ? id.lockParts : const <String>{}) : MedIdPart.values.toSet());
    final conditions = id == null
        ? const <String>[]
        : [
            if (id.useSavedConditions && !lockScreen)
              for (final c in ref.watch(healthConditionsProvider))
                if (c.active) c.name,
            if (id.useSavedConditions && lockScreen) ...id.record.strings('savedConditions'),
            ...id.conditions,
          ];
    final now = DateTime.now();
    final meds = id == null
        ? const <String>[]
        : [
            if (id.useSavedMeds && !lockScreen)
              for (final m in ref.watch(medicationsProvider))
                if (m.activeOn(now)) [m.name, ?m.strength, ?m.amount].join(' · '),
            if (id.useSavedMeds && lockScreen) ...id.record.strings('savedMeds'),
            ...id.extraMeds,
          ];

    // Keep the lock-screen copy of conditions and medications current.
    if (!lockScreen && id != null && id.onLockScreen) {
      final c = [
        if (id.useSavedConditions)
          for (final x in ref.watch(healthConditionsProvider))
            if (x.active) x.name,
      ];
      final m = [
        if (id.useSavedMeds)
          for (final x in ref.watch(medicationsProvider))
            if (x.activeOn(now)) [x.name, ?x.strength, ?x.amount].join(' · '),
      ];
      if (c.join('\n') != id.record.strings('savedConditions').join('\n') || m.join('\n') != id.record.strings('savedMeds').join('\n')) {
        final stamp = '${id.record.id}@${id.record.modifiedAt.toIso8601String()}';
        if (_lastSync != stamp) {
          _lastSync = stamp;
          Future.microtask(
            () => ref.read(trackerNotifierProvider.notifier).save(id.record.withFields({'savedConditions': c, 'savedMeds': m})),
          );
        }
      }
    }

    Widget section(String part, IconData icon, List<Widget> children) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: HubCard(title: medIdPartLabel(context, part), icon: icon, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
    );
    Widget line(String text, {String? sub, Widget? trailing}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: theme.textTheme.bodyLarge),
                if (sub != null && sub.isNotEmpty) Text(sub, style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );

    final body = <Widget>[];
    if (id != null) {
      final dob = id.birthDate;
      if (shown.contains(MedIdPart.name) && (id.name != null || dob != null)) {
        body.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (id.name != null) Text(id.name!, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                if (dob != null)
                  Text(
                    tr(context, 'Born ${DateFormat.yMMMd(context.dateLocale).format(dob)}', 'Nacimiento: ${DateFormat.yMMMd(context.dateLocale).format(dob)}'),
                    style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                  ),
              ],
            ),
          ),
        );
      }
      if (shown.contains(MedIdPart.plural) && id.pluralNote != null) {
        body.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cs.primaryContainer.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.record_voice_over_outlined, color: cs.onPrimaryContainer),
                  const SizedBox(width: 10),
                  Expanded(child: Text(id.pluralNote!, style: theme.textTheme.bodyLarge?.copyWith(color: cs.onPrimaryContainer))),
                ],
              ),
            ),
          ),
        );
      }
      final quick = [
        if (shown.contains(MedIdPart.blood) && id.bloodType != null) (tr(context, 'Blood type', 'Grupo sanguíneo'), id.bloodType!),
        if (shown.contains(MedIdPart.allergies)) (tr(context, 'Allergies', 'Alergias'), id.allergies.isEmpty ? tr(context, 'None recorded', 'Ninguna registrada') : '${id.allergies.length}'),
      ];
      if (quick.isNotEmpty) {
        body.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                for (final (i, (label, value)) in quick.indexed) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(
                    child: HubInset(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(value, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                          Text(label, style: theme.textTheme.labelMedium?.copyWith(color: cs.onSurfaceVariant)),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      }
      if (shown.contains(MedIdPart.allergies) && id.allergies.isNotEmpty) {
        body.add(
          section(MedIdPart.allergies, Icons.warning_amber_rounded, [
            for (final a in id.allergies)
              line(a.name, sub: a.reaction, trailing: a.severe ? HubPill(tr(context, 'Severe', 'Grave'), color: cs.error) : null),
          ]),
        );
      }
      if (shown.contains(MedIdPart.conditions) && conditions.isNotEmpty) {
        body.add(section(MedIdPart.conditions, PhosphorIcons.stethoscope(), [for (final c in conditions) line(c)]));
      }
      if (shown.contains(MedIdPart.meds) && meds.isNotEmpty) {
        body.add(section(MedIdPart.meds, PhosphorIcons.pill(), [for (final m in meds) line(m)]));
      }
      if (shown.contains(MedIdPart.contacts) && id.contacts.isNotEmpty) {
        body.add(
          section(MedIdPart.contacts, Icons.call_outlined, [
            for (final c in id.contacts)
              line(
                c.name.isEmpty ? c.phone : c.name,
                sub: [if (c.relation.isNotEmpty) c.relation, if (c.name.isNotEmpty) c.phone].join(' · '),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PrismButton(
                      label: tr(context, 'Call', 'Llamar'),
                      icon: Icons.call,
                      tone: PrismButtonTone.filled,
                      density: PrismControlDensity.compact,
                      onPressed: () => launchUrl(Uri(scheme: 'tel', path: _dial(c.phone))),
                    ),
                    const SizedBox(width: 6),
                    PrismIconButton(
                      icon: Icons.sms_outlined,
                      tooltip: tr(context, 'Text', 'Mensaje'),
                      size: 36,
                      onPressed: () => launchUrl(Uri(scheme: 'sms', path: _dial(c.phone))),
                    ),
                  ],
                ),
              ),
          ]),
        );
      }
      if (shown.contains(MedIdPart.notes) && (id.communication != null || id.notes != null)) {
        body.add(
          section(MedIdPart.notes, PhosphorIcons.info(), [
            if (id.communication != null) line(id.communication!, sub: tr(context, 'Communication', 'Comunicación')),
            if (id.notes != null) line(id.notes!),
          ]),
        );
      }
    }

    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'Medical ID', 'Ficha médica'),
        subtitle: lockScreen ? tr(context, 'Shown without unlocking', 'Visible sin desbloquear') : null,
        showBackButton: Navigator.of(context).canPop(),
        actions: [
          if (!lockScreen)
            PrismTopBarAction(
              icon: Icons.edit_outlined,
              tooltip: tr(context, 'Edit', 'Editar'),
              onPressed: () => showMedicalIdEditor(context),
            ),
        ],
      ),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: ClampedBody(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Row(
              children: [
                HubIconBadge(Icons.medical_information_outlined, color: cs.error, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    tr(context, 'In an emergency', 'En una emergencia'),
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (body.isEmpty) ...[
              HubCard(
                child: Text(
                  lockScreen
                      ? tr(
                          context,
                          'No medical information is shown here yet. To add some, open Health > Medical ID in Prism and choose what can be seen without unlocking.',
                          'Aún no se muestra información médica aquí. Para añadirla, abre Salud > Ficha médica en Prism y elige qué se puede ver sin desbloquear.',
                        )
                      : tr(
                          context,
                          'Keep the things a paramedic or doctor would need in one place: allergies, conditions, medications, who to call, and how to talk to the system.',
                          'Guarda en un sitio lo que necesitaría un sanitario: alergias, condiciones, medicamentos, a quién llamar y cómo hablar con el sistema.',
                        ),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              if (!lockScreen) ...[
                const SizedBox(height: 12),
                HubDashedButton(
                  label: tr(context, 'Set up Medical ID', 'Crear ficha médica'),
                  icon: PhosphorIcons.plus(),
                  onTap: () => showMedicalIdEditor(context),
                ),
              ],
            ] else
              ...body,
            if (!lockScreen && id != null) ...[
              const SizedBox(height: 4),
              Text(
                id.onLockScreen
                    ? tr(context, 'Shown on the lock screen: ${id.lockParts.length} of ${MedIdPart.values.length} parts.', 'En la pantalla de bloqueo: ${id.lockParts.length} de ${MedIdPart.values.length} partes.')
                    : tr(context, 'Not shown on the lock screen.', 'No se muestra en la pantalla de bloqueo.'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              tr(context, 'If someone is in danger, call your local emergency number.', 'Si alguien está en peligro, llama al número de emergencias local.'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────── Editor ─────────────────────────────

Future<void> showMedicalIdEditor(BuildContext context) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _MedicalIdEditor(scroll: scroll),
);

class _MedicalIdEditor extends ConsumerStatefulWidget {
  const _MedicalIdEditor({required this.scroll});
  final ScrollController scroll;
  @override
  ConsumerState<_MedicalIdEditor> createState() => _MedicalIdEditorState();
}

class _MedicalIdEditorState extends ConsumerState<_MedicalIdEditor> {
  late final MedicalId? _e = ref.read(medicalIdProvider);
  late final _name = TextEditingController(text: _e?.name ?? '');
  late DateTime? _dob = _e?.birthDate;
  late String? _blood = _e?.bloodType;
  late final _conditions = TextEditingController(text: _e?.conditions.join('\n') ?? '');
  late final _meds = TextEditingController(text: _e?.extraMeds.join('\n') ?? '');
  late bool _useConditions = _e?.useSavedConditions ?? true;
  late bool _useMeds = _e?.useSavedMeds ?? true;
  late final _plural = TextEditingController(text: _e?.pluralNote ?? '');
  late final _comms = TextEditingController(text: _e?.communication ?? '');
  late final _notes = TextEditingController(text: _e?.notes ?? '');
  late final List<(TextEditingController, TextEditingController, bool)> _allergies = [
    for (final a in _e?.allergies ?? const <MedAllergy>[]) (TextEditingController(text: a.name), TextEditingController(text: a.reaction), a.severe),
  ];
  late final List<(TextEditingController, TextEditingController, TextEditingController)> _contacts = [
    for (final c in _e?.contacts ?? const <MedContact>[])
      (TextEditingController(text: c.name), TextEditingController(text: c.relation), TextEditingController(text: c.phone)),
  ];
  late bool _lock = _e?.onLockScreen ?? false;
  late final Set<String> _parts = _e == null
      ? {MedIdPart.blood, MedIdPart.allergies, MedIdPart.meds, MedIdPart.contacts, MedIdPart.plural}
      : {..._e.lockParts};
  bool _saving = false;

  static const _bloodTypes = ['O+', 'O-', 'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-'];

  @override
  void dispose() {
    for (final c in [_name, _conditions, _meds, _plural, _comms, _notes]) {
      c.dispose();
    }
    for (final (a, b, _) in _allergies) {
      a.dispose();
      b.dispose();
    }
    for (final (a, b, c) in _contacts) {
      a.dispose();
      b.dispose();
      c.dispose();
    }
    super.dispose();
  }

  List<String> _lines(TextEditingController c) => [
    for (final l in c.text.split('\n'))
      if (l.trim().isNotEmpty) l.trim(),
  ];
  String? _t(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final now = DateTime.now();
    // The lock screen can't read Health's other records before unlocking,
    // so a copy of the saved conditions and medications is kept here.
    final fields = <String, Object?>{
      'name': _t(_name),
      'dob': _dob == null ? null : DateFormat('yyyy-MM-dd').format(_dob!),
      'blood': _blood,
      'allergies': [
        for (final (n, r, s) in _allergies)
          if (n.text.trim().isNotEmpty) {'name': n.text.trim(), 'reaction': r.text.trim(), 'severe': s},
      ],
      'conditions': _lines(_conditions),
      'meds': _lines(_meds),
      'useConditions': _useConditions,
      'useMeds': _useMeds,
      'savedConditions': [
        if (_useConditions)
          for (final c in ref.read(healthConditionsProvider))
            if (c.active) c.name,
      ],
      'savedMeds': [
        if (_useMeds)
          for (final m in ref.read(medicationsProvider))
            if (m.activeOn(now)) [m.name, ?m.strength, ?m.amount].join(' · '),
      ],
      'contacts': [
        for (final (n, r, p) in _contacts)
          if (p.text.trim().isNotEmpty) {'name': n.text.trim(), 'relation': r.text.trim(), 'phone': p.text.trim()},
      ],
      'plural': _t(_plural),
      'comms': _t(_comms),
      'lock': _lock,
      'lockParts': [for (final p in MedIdPart.values) if (_parts.contains(p)) p],
    };
    final n = ref.read(trackerNotifierProvider.notifier);
    if (_e == null) {
      await n.create(kind: medicalIdKind, title: 'Medical ID', body: _t(_notes), fields: fields, isPrivate: true);
    } else {
      await n.save(_e.record.copyWith(body: _t(_notes) ?? '').withFields(fields));
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final df = DateFormat.yMMMd(context.dateLocale);
    Widget field(TextEditingController c, String label, {String? hint, int lines = 1, TextInputType? kb}) => PrismTextField(
      controller: c,
      hintText: hint,
      minLines: 1,
      maxLines: lines,
      keyboardType: kb,
      textCapitalization: TextCapitalization.sentences,
    );
    Widget removeButton(VoidCallback onTap) => PrismIconButton(icon: Icons.close, tooltip: tr(context, 'Remove', 'Quitar'), size: 36, onPressed: onTap);

    return SafeArea(
      child: Column(
        children: [
          HealthSheetBar(title: tr(context, 'Medical ID', 'Ficha médica'), canSave: !_saving, onSave: _save),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  controller: widget.scroll,
                  padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 32),
                  children: [
                    HubInset(
                      child: Row(
                        children: [
                          Icon(PhosphorIcons.info(), size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              tr(
                                context,
                                'Write what a paramedic or doctor would need to know. Everything is optional.',
                                'Escribe lo que necesitaría saber un sanitario. Todo es opcional.',
                              ),
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                    HealthFormLabel(tr(context, 'Name to use', 'Nombre a usar'), optional: true),
                    field(_name, '', hint: tr(context, 'The name on your ID, or the one to call you', 'El nombre de tu documento o con el que llamarte')),
                    HealthFormLabel(tr(context, 'Date of birth', 'Fecha de nacimiento'), optional: true),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        PrismChip(
                          label: _dob == null ? tr(context, 'Pick a date', 'Elegir fecha') : df.format(_dob!),
                          selected: _dob != null,
                          onTap: () async {
                            final d = await showPrismDatePicker(
                              context: context,
                              initialDate: _dob ?? DateTime(2000),
                              firstDate: DateTime(1900),
                              lastDate: DateTime.now(),
                              initialDatePickerMode: DatePickerMode.year,
                            );
                            if (d != null) setState(() => _dob = d);
                          },
                        ),
                        if (_dob != null) PrismChip(label: tr(context, 'Clear', 'Quitar'), selected: false, onTap: () => setState(() => _dob = null)),
                      ],
                    ),
                    HealthFormLabel(tr(context, 'Blood type', 'Grupo sanguíneo'), optional: true),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final b in _bloodTypes)
                          PrismChip(label: b, selected: _blood == b, onTap: () => setState(() => _blood = _blood == b ? null : b)),
                      ],
                    ),
                    HealthFormLabel(tr(context, 'Allergies', 'Alergias'), optional: true),
                    for (final (i, (n, r, severe)) in _allergies.indexed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: HubInset(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(child: PrismTextField(controller: n, hintText: tr(context, 'Allergy, e.g. penicillin', 'Alergia, p. ej. penicilina'))),
                                  removeButton(() => setState(() {
                                    final (a, b, _) = _allergies.removeAt(i);
                                    a.dispose();
                                    b.dispose();
                                  })),
                                ],
                              ),
                              const SizedBox(height: 6),
                              PrismTextField(controller: r, hintText: tr(context, 'Reaction, e.g. hives', 'Reacción, p. ej. urticaria')),
                              const SizedBox(height: 6),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: PrismChip(
                                  label: tr(context, 'Severe', 'Grave'),
                                  selected: severe,
                                  onTap: () => setState(() => _allergies[i] = (n, r, !severe)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    HubDashedButton(
                      label: tr(context, 'Add an allergy', 'Añadir alergia'),
                      icon: PhosphorIcons.plus(),
                      onTap: () => setState(() => _allergies.add((TextEditingController(), TextEditingController(), false))),
                    ),
                    HealthFormLabel(tr(context, 'Conditions', 'Condiciones'), optional: true),
                    PrismSwitchRow(
                      title: tr(context, 'Include active conditions from Health', 'Incluir condiciones activas de Salud'),
                      value: _useConditions,
                      onChanged: (v) => setState(() => _useConditions = v),
                      padding: EdgeInsets.zero,
                    ),
                    const SizedBox(height: 6),
                    field(_conditions, '', hint: tr(context, 'Anything else, one per line', 'Cualquier otra, una por línea'), lines: 5),
                    HealthFormLabel(tr(context, 'Medications', 'Medicamentos'), optional: true),
                    PrismSwitchRow(
                      title: tr(context, 'Include current medications from Health', 'Incluir medicamentos actuales de Salud'),
                      value: _useMeds,
                      onChanged: (v) => setState(() => _useMeds = v),
                      padding: EdgeInsets.zero,
                    ),
                    const SizedBox(height: 6),
                    field(_meds, '', hint: tr(context, 'Anything else, one per line', 'Cualquier otro, uno por línea'), lines: 5),
                    HealthFormLabel(tr(context, 'Emergency contacts', 'Contactos de emergencia'), optional: true),
                    for (final (i, (n, r, p)) in _contacts.indexed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: HubInset(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(child: PrismTextField(controller: n, hintText: tr(context, 'Name', 'Nombre'))),
                                  removeButton(() => setState(() {
                                    final (a, b, c) = _contacts.removeAt(i);
                                    a.dispose();
                                    b.dispose();
                                    c.dispose();
                                  })),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Expanded(child: PrismTextField(controller: r, hintText: tr(context, 'Relationship', 'Relación'))),
                                  const SizedBox(width: 8),
                                  Expanded(child: PrismTextField(controller: p, hintText: tr(context, 'Phone', 'Teléfono'), keyboardType: TextInputType.phone)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    HubDashedButton(
                      label: tr(context, 'Add a contact', 'Añadir contacto'),
                      icon: PhosphorIcons.plus(),
                      onTap: () => setState(() => _contacts.add((TextEditingController(), TextEditingController(), TextEditingController()))),
                    ),
                    HealthFormLabel(tr(context, 'Note for responders', 'Nota para quien ayude'), optional: true),
                    field(
                      _plural,
                      '',
                      hint: tr(
                        context,
                        'I have a dissociative condition. I may not answer to my name, may seem confused or switch. Please speak calmly and tell me where I am.',
                        'Tengo una condición disociativa. Puede que no responda a mi nombre, parezca confusa o cambie. Por favor, habla con calma y dime dónde estoy.',
                      ),
                      lines: 5,
                    ),
                    if (_plural.text.trim().isEmpty)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: PrismChip(
                            label: tr(context, 'Use this example', 'Usar este ejemplo'),
                            selected: false,
                            onTap: () => setState(
                              () => _plural.text = tr(
                                context,
                                'I have a dissociative condition. I may not answer to my name, may seem confused or switch. Please speak calmly and tell me where I am.',
                                'Tengo una condición disociativa. Puede que no responda a mi nombre, parezca confusa o cambie. Por favor, habla con calma y dime dónde estoy.',
                              ),
                            ),
                          ),
                        ),
                      ),
                    HealthFormLabel(tr(context, 'Communication needs', 'Necesidades de comunicación'), optional: true),
                    field(_comms, '', hint: tr(context, 'e.g. may go non-verbal; can write answers', 'p. ej. puede dejar de hablar; puede escribir'), lines: 3),
                    HealthFormLabel(tr(context, 'Other information', 'Otra información'), optional: true),
                    field(_notes, '', hint: tr(context, 'Implants, devices, organ donor, insurance…', 'Implantes, dispositivos, donante, seguro…'), lines: 4),
                    HealthFormLabel(tr(context, 'Lock screen', 'Pantalla de bloqueo')),
                    PrismSwitchRow(
                      title: tr(context, 'Show on the lock screen', 'Mostrar en la pantalla de bloqueo'),
                      subtitle: tr(context, 'Anyone holding your phone could read the parts you choose without your PIN.', 'Cualquiera con tu teléfono podría leer las partes que elijas sin tu PIN.'),
                      value: _lock,
                      onChanged: (v) => setState(() => _lock = v),
                      padding: EdgeInsets.zero,
                    ),
                    PrismReveal(
                      open: _lock,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final p in MedIdPart.values)
                              PrismChip(
                                label: medIdPartLabel(context, p),
                                selected: _parts.contains(p),
                                onTap: () => setState(() => _parts.contains(p) ? _parts.remove(p) : _parts.add(p)),
                              ),
                          ],
                        ),
                      ),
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
