import 'package:prism_plurality/features/polls/hub/poll_card.dart';
import 'package:prism_plurality/features/polls/hub/poll_data.dart';
import 'package:prism_plurality/features/polls/hub/poll_model.dart';
import 'package:prism_plurality/features/polls/hub/poll_pages.dart';
import 'package:prism_plurality/features/polls/views/polls_list_screen.dart';
import 'package:prism_plurality/features/settings/providers/settings_providers.dart';
import 'package:prism_plurality/features/settings/providers/terminology_provider.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_expandable_section.dart';

/// Polls settings: appearance, cards, notifications, privacy and data.
class PollsFeatureSettingsScreen extends ConsumerWidget {
  const PollsFeatureSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pollsEnabled = ref.watch(pollsEnabledProvider);
    final theme = Theme.of(context);
    final terms = watchFullTerminology(context, ref);
    final s = ref.watch(pollSettingsProvider);
    final a = ref.read(pollActionsProvider);
    void save(String k, Object? v) => a.saveSettings({k: v});
    final me = ref.watch(pollIdentityProvider);
    final meName = me == null ? null : ref.watch(pollMemberMapProvider)[me]?.name;

    Widget section(String title, IconData icon, List<Widget> children, {bool open = false}) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: PrismExpandableSection(
        leading: Icon(icon, size: 20),
        title: Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        initiallyExpanded: open,
        children: [Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)],
      ),
    );
    Widget label(String t) => Padding(padding: const EdgeInsets.only(top: 10, bottom: 6), child: Text(t, style: theme.textTheme.labelLarge));
    Widget choice(String key, String current, List<(String, String, String)> items) => Wrap(spacing: 6, runSpacing: 6, children: [
      for (final (v, en, es) in items) PrismChip(label: tr(context, en, es), selected: current == v, onTap: () => save(key, v)),
    ]);
    Widget slider(String key, double value, double min, double max, String Function(double) fmt) => Row(children: [
      Expanded(child: Slider(value: value.clamp(min, max), min: min, max: max, divisions: (max - min).round(), label: fmt(value), onChanged: (v) => save(key, v.roundToDouble()))),
      SizedBox(width: 56, child: Text(fmt(value), textAlign: TextAlign.end)),
    ]);

    return PrismPageScaffold(
      topBar: PrismTopBar(title: context.l10n.featurePollsTitle, showBackButton: true),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: ClampedBody(
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 12, 16, NavBarInset.of(context) + 24),
          children: [
            Text(context.l10n.featurePollsDescription(terms.systemSingularLower), style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 12),
            PrismSurface(
              padding: EdgeInsets.zero,
              child: PrismSwitchRow(
                icon: AppIcons.pollOutlined,
                iconColor: theme.colorScheme.primary,
                title: context.l10n.featurePollsEnable,
                subtitle: context.l10n.featurePollsEnableSubtitle(terms.systemSingularLower),
                value: pollsEnabled,
                onChanged: (value) => ref.read(settingsNotifierProvider.notifier).updateFeatureToggle(pollsEnabled: value),
              ),
            ),
            const SizedBox(height: 14),
            section(tr(context, 'Polls page', 'Página de encuestas'), PhosphorIcons.layout(), open: true, [
              PrismListRow(
                leading: Icon(PhosphorIcons.textAa()),
                title: Text(tr(context, 'Subtitle', 'Subtítulo')),
                subtitle: Text(s.subtitle ?? tr(context, 'Decide together', 'Decidir en equipo')),
                onTap: () async {
                  final t = await askPollText(context, tr(context, 'Subtitle', 'Subtítulo'), initial: s.subtitle ?? '');
                  if (t != null) save('subtitle', t.isEmpty ? null : t);
                },
              ),
              label(tr(context, 'Header', 'Cabecera')),
              choice('header', s.headerLayout, [('large', 'Large title', 'Título grande'), ('compact', 'Compact', 'Compacta')]),
              PrismListRow(leading: Icon(PhosphorIcons.tabs()), title: Text(tr(context, 'Tabs', 'Pestañas')), subtitle: Text(tr(context, 'Reorder or hide', 'Ordenar u ocultar')), onTap: () => showPollTabEditor(context, ref)),
              PrismListRow(leading: Icon(PhosphorIcons.lightning()), title: Text(tr(context, 'Create banner and shortcuts', 'Banner y atajos')), onTap: () => showShortcutEditor(context, ref)),
              label(tr(context, 'Default sort', 'Orden por defecto')),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final x in PollSort.values) PrismChip(label: tr(context, pollSortLabel(x).$1, pollSortLabel(x).$2), selected: s.sort == x, onTap: () => save('sort', x.name)),
              ]),
              label(tr(context, 'Layout', 'Diseño')),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final x in PollLayout.values) PrismChip(label: tr(context, pollLayoutLabel(x).$1, pollLayoutLabel(x).$2), selected: s.layout == x, onTap: () => save('layout', x.name)),
              ]),
            ]),
            section(tr(context, 'Poll cards', 'Tarjetas'), PhosphorIcons.cards(), [
              label(tr(context, 'Show on cards', 'Mostrar en las tarjetas')),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final f in CardField.all)
                  PrismChip(
                    label: tr(context, CardField.label(f).$1, CardField.label(f).$2),
                    selected: s.cardFields.contains(f),
                    onTap: () => save('cardFields', (s.cardFields.contains(f) ? ({...s.cardFields}..remove(f)) : {...s.cardFields, f}).toList()),
                  ),
              ]),
              label(tr(context, 'Card size', 'Tamaño')),
              choice('cardSize', s.cardSize, [('compact', 'Compact', 'Compacta'), ('comfortable', 'Comfortable', 'Cómoda'), ('roomy', 'Roomy', 'Amplia')]),
              label(tr(context, 'Spacing', 'Espaciado')),
              slider('spacing', s.spacing, 4, 24, (v) => '${v.round()}'),
              label(tr(context, 'Corner rounding', 'Redondeo')),
              slider('radius', s.radius ?? 16, 0, 32, (v) => '${v.round()}'),
              label(tr(context, 'Background', 'Fondo')),
              choice('cardBg', s.cardBackground, [('tinted', 'Category tint', 'Tono de categoría'), ('plain', 'Plain', 'Liso'), ('accent', 'Accent', 'Acento')]),
              PrismSwitchRow(title: tr(context, 'Show cover images', 'Mostrar portadas'), icon: PhosphorIcons.image(), value: s.showCovers, onChanged: (v) => save('showCovers', v)),
              if (s.showCovers) ...[label(tr(context, 'Cover position', 'Posición de la portada')), choice('coverPos', s.coverPosition, [('left', 'Beside', 'Al lado'), ('top', 'Above', 'Arriba')])],
              label(tr(context, 'Status style', 'Estilo del estado')),
              choice('statusStyle', s.statusStyle, [('pill', 'Pill', 'Píldora'), ('dot', 'Dot', 'Punto'), ('text', 'Text', 'Texto')]),
              PrismSwitchRow(title: tr(context, 'Use category colours', 'Usar colores de categoría'), icon: PhosphorIcons.palette(), value: s.useCategoryColors, onChanged: (v) => save('categoryColors', v)),
            ]),
            section(tr(context, 'Results and charts', 'Resultados y gráficos'), PhosphorIcons.chartBar(), [
              label(tr(context, 'Bar style', 'Estilo de barra')),
              choice('barStyle', s.barStyle, [('rounded', 'Rounded', 'Redondeada'), ('thin', 'Thin', 'Fina'), ('segmented', 'Segmented', 'Segmentada')]),
              label(tr(context, 'Default chart', 'Gráfico por defecto')),
              choice('chart', s.chart, [('bars', 'Bars', 'Barras'), ('columns', 'Columns', 'Columnas'), ('donut', 'Donut', 'Anillo')]),
              PrismSwitchRow(title: tr(context, 'Use option colours', 'Usar colores de opción'), icon: PhosphorIcons.paintBucket(), value: s.useOptionColors, onChanged: (v) => save('optionColors', v)),
              label(tr(context, 'Animations', 'Animaciones')),
              choice('animations', s.animations, [('full', 'Full', 'Completas'), ('reduced', 'Reduced', 'Reducidas'), ('off', 'Off', 'Sin animación')]),
              Text(tr(context, 'Animations also stop when your device asks for reduced motion.', 'También se detienen si el dispositivo pide menos movimiento.'), style: theme.textTheme.bodySmall),
            ]),
            section(tr(context, 'Notifications', 'Avisos'), PhosphorIcons.bell(), [
              for (final n in PollNotice.all)
                PrismSwitchRow(title: tr(context, PollNotice.label(n).$1, PollNotice.label(n).$2), value: s.notice(n), onChanged: (v) => save('notice_$n', v)),
              label(tr(context, '“Closing soon” means', '“Cierra pronto” significa')),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final (h, en, es) in [(1, '1 hour before', '1 hora antes'), (6, '6 hours before', '6 horas antes'), (24, '1 day before', '1 día antes'), (72, '3 days before', '3 días antes')])
                  PrismChip(label: tr(context, en, es), selected: s.closingSoonHours == h, onTap: () => save('closingSoonHours', h)),
              ]),
              PrismListRow(
                leading: Icon(PhosphorIcons.moon()),
                title: Text(tr(context, 'Quiet hours', 'Horas de silencio')),
                subtitle: Text(s.quietStart == null || s.quietEnd == null
                    ? tr(context, 'Off', 'Desactivadas')
                    : '${fmtTime(context, DateTime(2000, 1, 1, s.quietStart! ~/ 60, s.quietStart! % 60))} – ${fmtTime(context, DateTime(2000, 1, 1, s.quietEnd! ~/ 60, s.quietEnd! % 60))}'),
                trailing: s.quietStart == null ? null : PrismIconButton(icon: PhosphorIcons.x(), tooltip: tr(context, 'Turn off', 'Desactivar'), onPressed: () => a.saveSettings({'quietStart': null, 'quietEnd': null})),
                onTap: () async {
                  final st = await showPrismTimePicker(context: context, initialTime: const TimeOfDay(hour: 22, minute: 0));
                  if (st == null || !context.mounted) return;
                  final en = await showPrismTimePicker(context: context, initialTime: const TimeOfDay(hour: 8, minute: 0));
                  if (en == null) return;
                  await a.saveSettings({'quietStart': st.hour * 60 + st.minute, 'quietEnd': en.hour * 60 + en.minute});
                },
              ),
              PrismSwitchRow(title: tr(context, 'Deliver silently', 'Entregar en silencio'), icon: PhosphorIcons.speakerSlash(), value: s.notifySilently, onChanged: (v) => save('silent', v)),
              if (me != null)
                PrismSwitchRow(
                  title: tr(context, 'Mute poll notifications for ${meName ?? 'me'}', 'Silenciar avisos para ${meName ?? 'mí'}'),
                  subtitle: tr(context, 'Applies while this headmate is the one voting.', 'Se aplica mientras vote este headmate.'),
                  icon: PhosphorIcons.bellSlash(),
                  value: s.mutedMembers.contains(me),
                  onChanged: (v) => save('mutedMembers', v ? [...s.mutedMembers, me] : ([...s.mutedMembers]..remove(me))),
                ),
              Text(tr(context, 'Each reminder is sent once, even if the app restarts.', 'Cada aviso se envía una sola vez, aunque la app se reinicie.'), style: theme.textTheme.bodySmall),
            ]),
            section(tr(context, 'Privacy and other pages', 'Privacidad y otras páginas'), PhosphorIcons.shieldCheck(), [
              PrismSwitchRow(title: tr(context, 'Show polls in Calendar', 'Mostrar en el Calendario'), icon: PhosphorIcons.calendarBlank(), value: s.calendarVisible, onChanged: (v) => save('calendar', v)),
              PrismSwitchRow(title: tr(context, 'Polls card on Home', 'Tarjeta en Inicio'), icon: PhosphorIcons.house(), value: s.homeCard, onChanged: (v) => save('homeCard', v)),
              PrismSwitchRow(title: tr(context, 'Polls section on headmate profiles', 'Sección en perfiles de headmates'), icon: PhosphorIcons.userCircle(), value: s.profileSection, onChanged: (v) => save('profileSection', v)),
              PrismSwitchRow(
                title: tr(context, 'Show poll questions in home-screen widgets', 'Mostrar preguntas en widgets'),
                subtitle: tr(context, 'Off by default: widgets show only counts so nothing private appears on your lock screen.', 'Desactivado por defecto: los widgets solo muestran recuentos.'),
                icon: PhosphorIcons.squaresFour(),
                value: s.widgetShowTitles,
                onChanged: (v) => save('widgetTitles', v),
              ),
              Text(tr(context, 'Anonymous polls never reveal who voted or what they chose — not in results, exports, activity, widgets or notifications.', 'Las encuestas anónimas nunca revelan quién votó ni qué eligió: ni en resultados, exportaciones, actividad, widgets ni avisos.'), style: theme.textTheme.bodySmall),
            ]),
            section(tr(context, 'Data', 'Datos'), PhosphorIcons.database(), [
              PrismListRow(leading: Icon(PhosphorIcons.export()), title: Text(tr(context, 'Export polls', 'Exportar encuestas')), subtitle: Text(tr(context, 'JSON, CSV or a printable PDF', 'JSON, CSV o PDF imprimible')), onTap: () => showPollExport(context, ref)),
              PrismListRow(leading: Icon(PhosphorIcons.trash()), title: Text(tr(context, 'Trash', 'Papelera')), subtitle: Text(tr(context, '${ref.watch(pollTrashProvider).length} polls', '${ref.watch(pollTrashProvider).length} encuestas')), onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PollTrashPage()))),
              PrismListRow(leading: Icon(PhosphorIcons.tag()), title: Text(tr(context, 'Categories', 'Categorías')), onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PollCategoriesPage()))),
              PrismListRow(
                leading: Icon(PhosphorIcons.notePencil()),
                title: Text(tr(context, 'Delete all drafts', 'Eliminar borradores')),
                subtitle: Text(tr(context, '${ref.watch(pollDraftsProvider).length} drafts', '${ref.watch(pollDraftsProvider).length} borradores')),
                onTap: () async {
                  final drafts = ref.read(pollDraftsProvider);
                  if (drafts.isEmpty) return;
                  if (!await PrismDialog.confirm(context: context, title: tr(context, 'Delete ${drafts.length} drafts?', '¿Eliminar ${drafts.length} borradores?'), confirmLabel: tr(context, 'Delete', 'Eliminar'), destructive: true)) return;
                  for (final d in drafts) {
                    await a.deleteRecord(d.id);
                  }
                },
              ),
              PrismListRow(
                leading: Icon(PhosphorIcons.arrowCounterClockwise()),
                title: Text(tr(context, 'Reset Polls appearance', 'Restablecer apariencia')),
                onTap: () async {
                  if (!await PrismDialog.confirm(context: context, title: tr(context, 'Reset appearance?', '¿Restablecer apariencia?'), message: tr(context, 'Tabs, layout and card choices go back to the defaults. Polls aren’t touched.', 'Pestañas, diseño y tarjetas vuelven a los valores por defecto. Las encuestas no cambian.'), confirmLabel: tr(context, 'Reset', 'Restablecer'))) return;
                  await a.saveSettings({
                    for (final k in ['tabs', 'hiddenTabs', 'layout', 'sort', 'cardFields', 'cardSize', 'spacing', 'radius', 'showCovers', 'coverPos', 'cardBg', 'barStyle', 'chart', 'animations', 'statusStyle', 'header', 'optionColors', 'categoryColors', 'shortcuts', 'showCreate', 'subtitle']) k: null,
                  });
                },
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

