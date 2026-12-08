import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/mood/center/mood_center_data.dart';
import 'package:prism_plurality/features/mood/center/mood_center_spaces.dart';
import 'package:prism_plurality/features/mood/center/mood_center_transfer.dart';
import 'package:prism_plurality/features/mood/center/mood_center_widgets.dart';
import 'package:prism_plurality/features/mood/providers/mood_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

Future<void> openMoodSettings(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => const MoodSettingsScreen()));

class MoodSettingsScreen extends ConsumerStatefulWidget {
  const MoodSettingsScreen({super.key});

  @override
  ConsumerState<MoodSettingsScreen> createState() => _MoodSettingsScreenState();
}

class _MoodSettingsScreenState extends ConsumerState<MoodSettingsScreen> {
  bool _includePrivate = false;

  Future<void> _set(Map<String, Object?> v) =>
      ref.read(moodCenterActionsProvider).saveSettings(v);

  Widget _header(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
        color: Theme.of(context).colorScheme.primary,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Future<void> _export() async {
    final data = buildMoodExport(
      entries: ref.read(moodEntriesProvider).value ?? const [],
      meta: ref.read(moodMetaProvider),
      custom: ref.read(trackerKindProvider(MoodKind.custom)).value ?? const [],
      influences:
          ref.read(trackerKindProvider(MoodKind.influence)).value ?? const [],
      questions: ref.read(moodQuestionsProvider),
      reflections:
          ref.read(trackerKindProvider(MoodKind.reflection)).value ?? const [],
      comfort:
          ref.read(trackerKindProvider(MoodKind.comfort)).value ?? const [],
      settings: ref.read(moodSettingsProvider).f,
      includePrivate: _includePrivate,
    );
    final text = const JsonEncoder.withIndent('  ').convert(data);
    try {
      final dir = await getTemporaryDirectory();
      final f = File(p.join(dir.path, 'prism-mood.json'));
      await f.writeAsString(text);
      await SharePlus.instance.share(
        ShareParams(files: [XFile(f.path)], subject: 'Prism mood'),
      );
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) {
        PrismToast.show(
          context,
          message: tr(
            context,
            'Copied to clipboard',
            'Copiado al portapapeles',
          ),
        );
      }
    }
  }

  Future<void> _import() async {
    String? text;
    try {
      final res = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json'],
        withData: true,
      );
      final f = res?.files.single;
      if (f == null) return;
      text = f.bytes != null
          ? utf8.decode(f.bytes!)
          : (f.path != null ? await File(f.path!).readAsString() : null);
    } catch (_) {}
    if (text == null || !mounted) return;
    int? n;
    try {
      final data = jsonDecode(text);
      if (data is Map<String, dynamic>) n = await importMoodExport(ref, data);
    } catch (_) {}
    if (!mounted) return;
    PrismToast.show(
      context,
      message: n == null
          ? tr(
              context,
              'That file isn’t a Prism mood export.',
              'Ese archivo no es una exportación de ánimo de Prism.',
            )
          : tr(context, 'Imported $n check-ins', 'Importados $n registros'),
    );
  }

  Future<void> _time(
    String key,
    String? current, {
    List<String>? list,
    int? index,
  }) async {
    final parts = (current ?? '20:00').split(':');
    final t = await showPrismTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.tryParse(parts[0]) ?? 20,
        minute: int.tryParse(parts.last) ?? 0,
      ),
    );
    if (t == null) return;
    final v =
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    if (list != null) {
      final next = [...list];
      if (index == null) {
        next.add(v);
      } else {
        next[index] = v;
      }
      next.sort();
      await _set({key: next.toSet().toList()});
    } else {
      await _set({key: v});
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final es = moodEs(context);
    final s = ref.watch(moodSettingsProvider);
    final members =
        ref.watch(activeMemberListProvider).value ?? const <Member>[];
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'Mood settings', 'Ajustes de ánimo'),
        showBackButton: true,
      ),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: ClampedBody(
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 32 + NavBarInset.of(context)),
          children: [
            _header(tr(context, 'Check-in', 'Registro')),
            PrismSurface(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final m in LogMode.values)
                    PrismListRow(
                      padding: const EdgeInsets.symmetric(
                        vertical: 6,
                        horizontal: 4,
                      ),
                      leading: Icon(
                        s.mode == m
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        color: s.mode == m ? theme.colorScheme.primary : null,
                      ),
                      title: Text(es ? m.es : m.en),
                      subtitle: Text(m.descEn),
                      onTap: () => _set({'mode': m.name}),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              s.mode == LogMode.custom
                  ? tr(
                      context,
                      'Turn sections on or off and drag to reorder them.',
                      'Activa o desactiva secciones y arrastra para ordenarlas.',
                    )
                  : tr(
                      context,
                      'Drag to reorder sections. Switch to Custom to pick which ones appear.',
                      'Arrastra para ordenar. Cambia a Personalizado para elegir cuáles aparecen.',
                    ),
              style: muted,
            ),
            const SizedBox(height: 6),
            PrismSurface(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: ReorderableListView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                onReorderItem: (a, b) {
                  final l = [...s.sectionOrder];
                  final x = l.removeAt(a);
                  l.insert(b, x);
                  _set({
                    'order': [for (final v in l) v.name],
                  });
                },
                children: [
                  for (var i = 0; i < s.sectionOrder.length; i++)
                    PrismListRow(
                      key: ValueKey(s.sectionOrder[i]),
                      dense: true,
                      leading: ReorderableDragStartListener(
                        index: i,
                        child: const Icon(Icons.drag_indicator),
                      ),
                      title: Text(
                        es ? s.sectionOrder[i].es : s.sectionOrder[i].en,
                      ),
                      trailing: s.mode == LogMode.custom
                          ? Switch(
                              value: s.customSections.contains(
                                s.sectionOrder[i],
                              ),
                              onChanged: (v) {
                                final next = {...s.customSections};
                                v
                                    ? next.add(s.sectionOrder[i])
                                    : next.remove(s.sectionOrder[i]);
                                _set({
                                  'sections': [for (final x in next) x.name],
                                });
                              },
                            )
                          : (s.sections.contains(s.sectionOrder[i])
                                ? Icon(
                                    Icons.check,
                                    size: 18,
                                    color: theme.colorScheme.primary,
                                  )
                                : null),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            PrismSurface(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  PrismSelect<MoodDisplay>(
                    labelText: tr(
                      context,
                      'Show moods as',
                      'Mostrar ánimos como',
                    ),
                    value: s.display,
                    items: [
                      for (final d in MoodDisplay.values)
                        PrismSelectItem(
                          value: d,
                          label: moodDisplayLabel(d, es),
                        ),
                    ],
                    onChanged: (v) => _set({'display': v?.name}),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (final d in MoodDisplay.values)
                        Expanded(
                          child: Center(
                            child: MoodGlyph('calm', size: 34, display: d),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  PrismSelect<ScaleStyle>(
                    labelText: tr(context, 'Scales', 'Escalas'),
                    value: s.scaleStyle,
                    items: [
                      for (final d in ScaleStyle.values)
                        PrismSelectItem(
                          value: d,
                          label: scaleStyleLabel(d, es),
                        ),
                    ],
                    onChanged: (v) => _set({'scaleStyle': v?.name}),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            PrismSurface(
              padding: EdgeInsets.zero,
              child: PrismSwitchRow(
                icon: Icons.person_pin_outlined,
                title: tr(
                  context,
                  'Fill in who’s fronting',
                  'Rellenar con quien está al frente',
                ),
                subtitle: tr(
                  context,
                  'New check-ins start with the current fronter. You can always change it. Logging a mood never records a switch.',
                  'Los registros empiezan con quien está al frente. Siempre puedes cambiarlo. Registrar un ánimo nunca registra un cambio.',
                ),
                value: s.autoFronter,
                onChanged: (v) => _set({'autoFronter': v}),
              ),
            ),

            _header(tr(context, 'Overview', 'Resumen')),
            PrismSurface(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: ReorderableListView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                onReorderItem: (a, b) {
                  final l = [...s.dashOrder];
                  final x = l.removeAt(a);
                  l.insert(b, x);
                  _set({
                    'dash': [for (final v in l) v.name],
                  });
                },
                children: [
                  for (var i = 0; i < s.dashOrder.length; i++)
                    PrismListRow(
                      key: ValueKey(s.dashOrder[i]),
                      dense: true,
                      leading: ReorderableDragStartListener(
                        index: i,
                        child: const Icon(Icons.drag_indicator),
                      ),
                      title: Text(es ? s.dashOrder[i].es : s.dashOrder[i].en),
                      trailing: Switch(
                        value: !s.dashHidden.contains(s.dashOrder[i]),
                        onChanged: (v) {
                          final next = {...s.dashHidden};
                          v
                              ? next.remove(s.dashOrder[i])
                              : next.add(s.dashOrder[i]);
                          _set({
                            'dashHidden': [for (final x in next) x.name],
                          });
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            PrismSurface(
              padding: EdgeInsets.zero,
              child: PrismSwitchRow(
                icon: Icons.local_fire_department_outlined,
                title: tr(context, 'Show check-in streaks', 'Mostrar rachas'),
                subtitle: tr(
                  context,
                  'Off by default. Streaks are only ever encouraging; missing a day is never pointed out.',
                  'Desactivado por defecto. Las rachas solo animan; nunca se señala un día sin registrar.',
                ),
                value: s.streaks,
                onChanged: (v) => _set({'streaks': v}),
              ),
            ),

            _header(tr(context, 'Reminders', 'Recordatorios')),
            PrismSurface(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PrismSwitchRow(
                    icon: Icons.notifications_outlined,
                    title: tr(
                      context,
                      'Gentle check-in reminders',
                      'Recordatorios suaves',
                    ),
                    value: s.remindersOn,
                    onChanged: (v) => _set({
                      'reminders': v,
                      if (v && s.reminderTimes.isEmpty) 'times': ['20:00'],
                    }),
                  ),
                  if (s.remindersOn) ...[
                    for (final (i, t) in s.reminderTimes.indexed)
                      PrismListRow(
                        dense: true,
                        leading: const Icon(Icons.schedule),
                        title: Text(t),
                        onTap: () =>
                            _time('times', t, list: s.reminderTimes, index: i),
                        trailing: PrismIconButton(
                          icon: Icons.close,
                          size: 32,
                          tooltip: tr(context, 'Remove', 'Quitar'),
                          onPressed: () => _set({
                            'times': [...s.reminderTimes]..removeAt(i),
                          }),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: PrismButton(
                        label: tr(context, 'Add a time', 'Añadir hora'),
                        icon: Icons.add,
                        density: PrismControlDensity.compact,
                        onPressed: () =>
                            _time('times', null, list: s.reminderTimes),
                      ),
                    ),
                    PrismListRow(
                      dense: true,
                      leading: const Icon(Icons.bedtime_outlined),
                      title: Text(
                        tr(context, 'Quiet hours', 'Horas de silencio'),
                      ),
                      subtitle: Text(
                        s.quietStart == null
                            ? tr(
                                context,
                                'None. Tap to set a start.',
                                'Ninguna. Toca para fijar el inicio.',
                              )
                            : '${s.quietStart} – ${s.quietEnd ?? '07:00'}',
                      ),
                      onTap: () async {
                        await _time('quietStart', s.quietStart ?? '22:00');
                        if (!mounted) return;
                        await _time('quietEnd', s.quietEnd ?? '07:00');
                      },
                      trailing: s.quietStart == null
                          ? null
                          : PrismIconButton(
                              icon: Icons.close,
                              size: 32,
                              tooltip: tr(context, 'Clear', 'Quitar'),
                              onPressed: () =>
                                  _set({'quietStart': null, 'quietEnd': null}),
                            ),
                    ),
                  ],
                  PrismSwitchRow(
                    icon: Icons.visibility_off_outlined,
                    title: tr(
                      context,
                      'Private notification previews',
                      'Vistas previas privadas',
                    ),
                    subtitle: tr(
                      context,
                      'Reminders just say “Prism · A gentle reminder.” They never show anything you logged either way.',
                      'Los recordatorios solo dicen «Prism · Un recordatorio». Nunca muestran lo que registraste.',
                    ),
                    value: s.privatePreviews,
                    onChanged: (v) => _set({'privatePreviews': v}),
                  ),
                ],
              ),
            ),

            _header(tr(context, 'Headmates', 'Headmates')),
            Text(
              tr(
                context,
                'Give a headmate their own check-in mode, display and scales.',
                'Da a un headmate su propio modo, forma de mostrar y escalas.',
              ),
              style: muted,
            ),
            const SizedBox(height: 6),
            PrismSurface(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (final m in members)
                    PrismListRow(
                      dense: true,
                      leading: MoodHeadmateAvatar(m.id, size: 28),
                      title: Text(m.effectiveName(preferDisplayName: prefer)),
                      subtitle: s.memberPrefs(m.id).isEmpty
                          ? Text(
                              tr(
                                context,
                                'Same as everyone',
                                'Igual que todos',
                              ),
                            )
                          : Text(s.memberPrefs(m.id).values.join(' · ')),
                      showChevron: true,
                      onTap: () => PrismSheet.show<void>(
                        context: context,
                        title: m.effectiveName(preferDisplayName: prefer),
                        builder: (_) => Padding(
                          padding: const EdgeInsets.all(16),
                          child: MemberMoodPrefs(memberId: m.id),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            _header(tr(context, 'Your data', 'Tus datos')),
            PrismSurface(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PrismSwitchRow(
                    icon: Icons.lock_outline,
                    title: tr(
                      context,
                      'Include private entries in exports',
                      'Incluir privados al exportar',
                    ),
                    value: _includePrivate,
                    onChanged: (v) => setState(() => _includePrivate = v),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: PrismButton(
                            label: tr(
                              context,
                              'Export / back up',
                              'Exportar / copia',
                            ),
                            icon: Icons.ios_share,
                            onPressed: _export,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: PrismButton(
                            label: tr(context, 'Import', 'Importar'),
                            icon: Icons.download_outlined,
                            onPressed: _import,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      tr(
                        context,
                        'Everything works offline and is saved with the rest of your Prism data, so it’s included in Prism backups and sync. To edit many check-ins at once, open History and tap Select.',
                        'Todo funciona sin conexión y se guarda con el resto de tus datos de Prism, así que entra en las copias y la sincronización. Para editar muchos registros a la vez, abre Historial y toca Seleccionar.',
                      ),
                      style: muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
