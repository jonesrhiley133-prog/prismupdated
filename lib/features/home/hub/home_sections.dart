import 'dart:async';

import 'package:prism_plurality/features/care/care_screen.dart' show openCare;
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/core/features/feature_state.dart';
import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/core/services/local_notification_service.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/preferences/dashboard_preferences.dart';
import 'package:prism_plurality/features/alter_status/status_providers.dart';
import 'package:prism_plurality/features/calendar/providers/calendar_data_provider.dart';
import 'package:prism_plurality/features/calendar/views/edit_event_sheet.dart';
import 'package:prism_plurality/features/calendar/views/event_detail_sheet.dart';
import 'package:prism_plurality/features/cycle/providers/cycle_providers.dart';
import 'package:prism_plurality/features/finance/views/finance_editors.dart';
import 'package:prism_plurality/features/fronting/views/add_front_session_sheet.dart';
import 'package:prism_plurality/features/fronting_roles/roles_data.dart';
import 'package:prism_plurality/features/habits/providers/habit_providers.dart';
import 'package:prism_plurality/features/home/hub/home_activity.dart';
import 'package:prism_plurality/features/home/hub/home_data.dart';
import 'package:prism_plurality/features/home/widgets/home_dashboard.dart';
import 'package:prism_plurality/features/insights/providers/insight_providers.dart';
import 'package:prism_plurality/features/journal/views/journal_editor_sheet.dart';
import 'package:prism_plurality/features/launch/launch_settings.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/members/widgets/note_sheet.dart';
import 'package:prism_plurality/features/mood/views/log_mood_sheet.dart';
import 'package:prism_plurality/features/mood/widgets/mood_level.dart';
import 'package:prism_plurality/features/music/services/music_player.dart';
import 'package:prism_plurality/features/music/views/mini_player.dart' show openNowPlaying;
import 'package:prism_plurality/features/music/views/music_widgets.dart' show TrackArt;
import 'package:prism_plurality/features/seasonal/seasonal_providers.dart';
import 'package:prism_plurality/features/settings/providers/settings_providers.dart';
import 'package:prism_plurality/features/voice/voice_engine.dart';
import 'package:prism_plurality/features/voice/voice_library.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/extensions/duration_extensions.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/member_avatar.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

DateTime _today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

/// A section's title: the system's own title when set, else the default.
String homeSectionTitle(BuildContext context, String id, HomeLayout layout) {
  final custom = layout.titles[id]?.trim();
  if (custom != null && custom.isNotEmpty) return custom;
  return homeSectionLabel(context, id);
}

String homeSectionLabel(BuildContext context, String id) => switch (id) {
  HomeSection.welcome => tr(context, 'Welcome', 'Bienvenida'),
  HomeSection.fronting => tr(context, 'Currently fronting', 'Al frente ahora'),
  HomeSection.statusBoard => tr(context, 'System status board', 'Tablero de estados'),
  HomeSection.dock => tr(context, 'Quick actions', 'Acciones rápidas'),
  HomeSection.today => tr(context, 'Today at a glance', 'Hoy de un vistazo'),
  HomeSection.upcoming => tr(context, 'Upcoming', 'Próximamente'),
  HomeSection.motto => tr(context, 'Motto', 'Lema'),
  HomeSection.music => tr(context, 'Music', 'Música'),
  HomeSection.activity => tr(context, 'Activity', 'Actividad'),
  HomeSection.discord => 'Discord',
  HomeSection.stories => tr(context, 'Stories & statuses', 'Historias y estados'),
  _ => dashboardWidgetLabel(context, id),
};

String frontingStyleLabel(BuildContext context, String s) => switch (s) {
  FrontingStyle.hero => tr(context, 'Spotlight', 'Destacado'),
  FrontingStyle.compact => tr(context, 'Compact', 'Compacto'),
  FrontingStyle.grid => tr(context, 'Grid', 'Cuadrícula'),
  _ => tr(context, 'List', 'Lista'),
};

// ─────────────────────────────── Welcome ───────────────────────────────

/// Ticks once a minute so the clock and relative times stay current.
final _minuteProvider = StreamProvider<DateTime>((ref) {
  // Lines up with the start of each minute; every timer is cancelled when
  // nothing is listening.
  Timer? timer;
  final out = StreamController<DateTime>();
  void schedule() {
    final now = DateTime.now();
    out.add(now);
    timer = Timer(Duration(seconds: 60 - now.second, milliseconds: -now.millisecond), schedule);
  }

  schedule();
  ref.onDispose(() {
    timer?.cancel();
    out.close();
  });
  return out.stream;
});

class HomeWelcome extends ConsumerWidget {
  const HomeWelcome({super.key, required this.onCustomize});
  final VoidCallback onCustomize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final s = ref.watch(homeSettingsProvider);
    final now = ref.watch(_minuteProvider).value ?? DateTime.now();
    final system = (ref.watch(systemNameProvider) ?? '').trim();
    final primary = ref.watch(primaryFronterIdProvider);
    final names = ref.watch(memberNameMapProvider);
    final es = !Localizations.localeOf(context).languageCode.startsWith('en');
    final base = buildGreeting(
      preset: GreetingPreset.welcomeBack,
      custom: '',
      systemName: system,
      primaryFronter: primary == null ? null : names[primary],
      now: now,
      es: es,
    );
    final since = ref.watch(lastFrontingChangeProvider);
    final weather = s.showWeather ? ref.watch(currentWeatherProvider) : null;
    final banner = s.banner;

    final header = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (s.showGreeting)
                VoiceText(
                  VoiceContext.greeting,
                  fallback: base,
                  feature: 'home',
                  vars: {'name': system.isEmpty ? (es ? 'equipo' : 'friend') : system},
                  memberId: primary,
                  maxLines: 2,
                  style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                )
              else
                Text(
                  system.isEmpty ? 'Prism' : system,
                  style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
              const SizedBox(height: 4),
              Text(
                [
                  if (s.showClock) '${DateFormat.MMMMEEEEd(context.dateLocale).format(now)} · ${context.formatTime(now)}',
                  if (since != null)
                    tr(context, 'Fronting since ${context.formatTime(since)}', 'Al frente desde ${context.formatTime(since)}'),
                ].join('  ·  '),
                style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Wrap(
          spacing: 8,
          children: [
            HubRoundButton(
              icon: PhosphorIcons.bell(),
              tooltip: tr(context, 'Notifications', 'Notificaciones'),
              onTap: () => showHomeNotificationCenter(context, ref),
            ),
            if (weather != null)
              HubRoundButton(
                icon: _weatherIcon(weather.name),
                tooltip: tr(context, 'Weather', 'Tiempo'),
                onTap: () => context.push(AppRoutePaths.environment),
              ),
            HubRoundButton(
              icon: AppIcons.add,
              tooltip: tr(context, 'Create', 'Crear'),
              filled: true,
              onTap: () => showQuickCreate(context, ref),
            ),
            HubRoundButton(
              icon: PhosphorIcons.slidersHorizontal(),
              tooltip: tr(context, 'Customize Home', 'Personalizar inicio'),
              onTap: onCustomize,
            ),
          ],
        ),
      ],
    );
    if (banner == null) return Padding(padding: const EdgeInsets.fromLTRB(2, 4, 2, 4), child: header);
    return HubCard(
      background: banner,
      padding: const EdgeInsets.fromLTRB(16, 16, 12, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [header, const SizedBox(height: 72)],
      ),
    );
  }
}

IconData _weatherIcon(String name) {
  final n = name.toLowerCase();
  if (n.contains('rain') || n.contains('storm') || n.contains('drizzle')) return PhosphorIcons.cloudRain();
  if (n.contains('snow')) return PhosphorIcons.snowflake();
  if (n.contains('clear') || n.contains('sun')) return PhosphorIcons.sun();
  if (n.contains('fog') || n.contains('mist')) return PhosphorIcons.cloudFog();
  return PhosphorIcons.cloud();
}

/// Upcoming notifications that Prism has scheduled, soonest first.
Future<void> showHomeNotificationCenter(BuildContext context, WidgetRef ref) async {
  final pending = await ref.read(localNotificationServiceProvider).pendingNotificationRequests();
  if (!context.mounted) return;
  await PrismSheet.show(
    context: context,
    title: tr(context, 'Notifications', 'Notificaciones'),
    builder: (ctx) {
      final theme = Theme.of(ctx);
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              pending.isEmpty
                  ? tr(ctx, 'Nothing scheduled right now.', 'No hay nada programado ahora.')
                  : tr(ctx, '${pending.length} scheduled', '${pending.length} programadas'),
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            for (final p in pending.take(30))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: HubInset(
                  child: Row(
                    children: [
                      HubIconBadge(PhosphorIcons.bell(), size: 32),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(p.title ?? '', style: theme.textTheme.titleSmall),
                            if ((p.body ?? '').isNotEmpty) Text(p.body!, style: theme.textTheme.bodySmall),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            PrismButton(
              label: tr(ctx, 'Notification settings', 'Ajustes de notificaciones'),
              icon: PhosphorIcons.gear(),
              onPressed: () {
                Navigator.of(ctx).pop();
                context.push(AppRoutePaths.settingsNotifications);
              },
            ),
          ],
        ),
      );
    },
  );
}

/// The "+" menu: create something from Home.
Future<void> showQuickCreate(BuildContext context, WidgetRef ref) => showHubActions(
  context,
  title: tr(context, 'Create', 'Crear'),
  actions: [
    HubAction(AppIcons.swapHoriz, tr(context, 'Log a front change', 'Registrar cambio de frente'),
        () => AddFrontSessionSheet.show(context)),
    HubAction(AppIcons.navMood, tr(context, 'Mood check-in', 'Registro de ánimo'), () => showLogMoodSheet(context)),
    if (ref.read(featureEnabledProvider('journal')))
      HubAction(AppIcons.navJournal, tr(context, 'Journal entry', 'Entrada de diario'), () => showJournalEditor(context)),
    if (ref.read(featureEnabledProvider('notes')))
      HubAction(AppIcons.navNotes, tr(context, 'Note', 'Nota'), () => _newNote(context)),
    HubAction(AppIcons.navCalendar, tr(context, 'Event', 'Evento'), () => showEditEventSheet(context)),
    if (ref.read(featureEnabledProvider('finance')))
      HubAction(PhosphorIcons.wallet(), tr(context, 'Transaction', 'Movimiento'), () => showTxnEditor(context)),
    HubAction(PhosphorIcons.chatCircleText(), tr(context, 'Status', 'Estado'), () => context.push('/statuses')),
  ],
);

void _newNote(BuildContext context) => PrismSheet.showFullScreen(
  context: context,
  builder: (context, scrollController) => NoteSheet(scrollController: scrollController),
);

// ─────────────────────────── Currently fronting ───────────────────────────

/// Who is recorded as fronting. Shows only recorded sessions and statuses;
/// it never guesses.
class FrontingHero extends ConsumerWidget {
  const FrontingHero({super.key, required this.style, this.title});
  final String style;
  final String? title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final roles = ref.watch(currentRolesProvider);
    final types = ref.watch(frontStatusTypesProvider);
    final members = {
      for (final m in ref.watch(userVisibleMembersProvider).value ?? const <Member>[]) m.id: m,
    };
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    final lang = Localizations.localeOf(context).languageCode;
    final statuses = ref.watch(publicStatusesProvider(lang));
    final now = ref.watch(_minuteProvider).value ?? DateTime.now();

    final fronting = [
      for (final r in roles)
        if (statusById(types, r.statusId)?.activeFronting ?? false)
          if (members[r.memberId] case final m?) (r, m),
    ]..sort((a, b) => (a.$1.statusId == kPrimary ? 0 : 1).compareTo(b.$1.statusId == kPrimary ? 0 : 1));

    if (fronting.isEmpty) {
      return HubCard(
        title: title,
        icon: PhosphorIcons.userFocus(),
        child: Row(
          children: [
            Expanded(
              child: Text(
                tr(context, 'No one is recorded as fronting.', 'Nadie figura al frente.'),
                style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              ),
            ),
            PrismButton(
              label: tr(context, 'Log front', 'Registrar'),
              icon: AppIcons.swapHoriz,
              density: PrismControlDensity.compact,
              onPressed: () => AddFrontSessionSheet.show(context),
            ),
          ],
        ),
      );
    }

    String nameOf(Member m) => m.effectiveName(preferDisplayName: prefer);
    String sinceOf(MemberRole r) {
      final t = r.since;
      if (t == null) return '';
      final d = now.difference(t);
      return d.inMinutes < 1 ? tr(context, 'just now', 'ahora') : d.toRoundedString();
    }

    Widget avatar(Member m, double size, {bool crown = false}) => Stack(
      clipBehavior: Clip.none,
      children: [
        MemberAvatar(
          avatarImageData: m.avatarImageData,
          memberName: nameOf(m),
          emoji: m.emoji,
          customColorEnabled: m.customColorEnabled,
          customColorHex: m.customColorHex,
          size: size,
        ),
        if (crown)
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(color: cs.primary, shape: BoxShape.circle),
              child: Icon(PhosphorIcons.crownSimple(PhosphorIconsStyle.fill), size: size * 0.22, color: cs.onPrimary),
            ),
          ),
      ],
    );

    List<Widget> chips(MemberRole r, Member m) {
      final t = statusById(types, r.statusId);
      final st = statuses[m.id];
      return [
        if (t != null) HubPill('${t.emoji} ${t.name}', color: t.colorValue),
        if (st != null) HubPill(st.title, color: Color(st.color)),
        if ((m.pronouns ?? '').trim().isNotEmpty) HubPill(m.pronouns!.trim()),
      ];
    }

    void open() => context.push(AppRoutePaths.whosThere);
    final label = tr(context, 'Currently fronting: ', 'Al frente: ') + fronting.map((f) => nameOf(f.$2)).join(', ');

    final Widget body;
    switch (style) {
      case FrontingStyle.compact:
        body = Row(
          children: [
            SizedBox(
              width: 28.0 + 22 * (fronting.length.clamp(1, 4) - 1) + 12,
              height: 40,
              child: Stack(
                children: [
                  for (final (i, f) in fronting.take(4).indexed)
                    Positioned(left: i * 22.0, child: avatar(f.$2, 40)),
                ],
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(fronting.map((f) => nameOf(f.$2)).join(', '),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium),
                  Text(sinceOf(fronting.first.$1), style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ],
        );
      case FrontingStyle.grid:
        body = LayoutBuilder(
          builder: (context, c) {
            final cols = (c.maxWidth / 150).floor().clamp(2, 6);
            final w = (c.maxWidth - (cols - 1) * 8) / cols;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in fronting)
                  SizedBox(
                    width: w,
                    child: HubInset(
                      child: Column(
                        children: [
                          avatar(f.$2, 52, crown: f.$1.statusId == kPrimary),
                          const SizedBox(height: 6),
                          Text(nameOf(f.$2), maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall),
                          Text(statusById(types, f.$1.statusId)?.name ?? '', style: theme.textTheme.labelSmall),
                          Text(sinceOf(f.$1), style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      case FrontingStyle.list:
        body = Column(
          children: [
            for (final f in fronting)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    avatar(f.$2, 36, crown: f.$1.statusId == kPrimary),
                    const SizedBox(width: 10),
                    Expanded(child: Text(nameOf(f.$2), style: theme.textTheme.titleSmall)),
                    Text('${statusById(types, f.$1.statusId)?.name ?? ''} · ${sinceOf(f.$1)}',
                        style: theme.textTheme.labelMedium?.copyWith(color: cs.onSurfaceVariant)),
                  ],
                ),
              ),
          ],
        );
      default:
        final (r, m) = fronting.first;
        final quote = statuses[m.id]?.message?.trim();
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                avatar(m, 72, crown: r.statusId == kPrimary),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(nameOf(m),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      Wrap(spacing: 6, runSpacing: 6, children: chips(r, m)),
                      if (sinceOf(r).isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(tr(context, 'For ${sinceOf(r)}', 'Desde hace ${sinceOf(r)}'),
                            style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                      ],
                    ],
                  ),
                ),
                Icon(AppIcons.chevronRight, color: cs.onSurfaceVariant),
              ],
            ),
            if (quote != null && quote.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('“$quote”', style: theme.textTheme.bodyMedium?.copyWith(fontStyle: FontStyle.italic)),
            ],
            if (fronting.length > 1) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  for (final f in fronting.skip(1))
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        avatar(f.$2, 28),
                        const SizedBox(width: 6),
                        Text(nameOf(f.$2), style: theme.textTheme.labelLarge),
                      ],
                    ),
                ],
              ),
            ],
          ],
        );
    }

    return Semantics(
      label: label,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: open,
        onLongPress: () => AddFrontSessionSheet.show(context),
        child: HubCard(
          title: style == FrontingStyle.hero ? null : title,
          icon: PhosphorIcons.userFocus(),
          child: ExcludeSemantics(child: body),
        ),
      ),
    );
  }
}

// ─────────────────────────── Status board ───────────────────────────

/// Everyone with a current status, expandable.
class HomeStatusBoard extends ConsumerStatefulWidget {
  const HomeStatusBoard({super.key, this.title});
  final String? title;

  @override
  ConsumerState<HomeStatusBoard> createState() => _HomeStatusBoardState();
}

class _HomeStatusBoardState extends ConsumerState<HomeStatusBoard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final statuses = ref.watch(publicStatusesProvider(lang)).values.toList()
      ..sort((a, b) => (b.setAt ?? DateTime(0)).compareTo(a.setAt ?? DateTime(0)));
    final members = {
      for (final m in ref.watch(userVisibleMembersProvider).value ?? const <Member>[]) m.id: m,
    };
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    final rows = [for (final s in statuses) if (members[s.memberId] case final m?) (s, m)];
    final shown = _open ? rows : rows.take(3).toList();
    return HubCard(
      title: widget.title,
      icon: PhosphorIcons.squaresFour(),
      trailing: rows.length > 3
          ? HubPill(
              _open ? tr(context, 'Less', 'Menos') : tr(context, 'All ${rows.length}', 'Todos (${rows.length})'),
              icon: _open ? PhosphorIcons.caretUp() : PhosphorIcons.caretDown(),
              onTap: () => setState(() => _open = !_open),
            )
          : null,
      onOpen: () => context.push('/statuses'),
      child: rows.isEmpty
          ? Text(tr(context, 'No statuses set right now.', 'No hay estados ahora.'), style: theme.textTheme.bodySmall)
          : Column(
              children: [
                for (final (s, m) in shown)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        MemberAvatar(
                          avatarImageData: m.avatarImageData,
                          memberName: m.effectiveName(preferDisplayName: prefer),
                          emoji: m.emoji,
                          customColorEnabled: m.customColorEnabled,
                          customColorHex: m.customColorHex,
                          size: 32,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(m.effectiveName(preferDisplayName: prefer), style: theme.textTheme.titleSmall),
                              if ((s.message ?? '').isNotEmpty)
                                Text(s.message!, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                            ],
                          ),
                        ),
                        HubPill(s.title, color: Color(s.color)),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

// ─────────────────────────────── Dock ───────────────────────────────

(IconData, String) homeActionMeta(BuildContext context, String id) => switch (id) {
  HomeAction.notes => (AppIcons.navNotes, tr(context, 'Notes', 'Notas')),
  HomeAction.finance => (PhosphorIcons.wallet(), tr(context, 'Finances', 'Finanzas')),
  HomeAction.headmates => (AppIcons.navMembers, tr(context, 'Headmates', 'Integrantes')),
  HomeAction.sleep => (AppIcons.bedtimeOutlined, tr(context, 'Sleep', 'Sueño')),
  HomeAction.school => (PhosphorIcons.graduationCap(), tr(context, 'School', 'Escuela')),
  HomeAction.polls => (PhosphorIcons.chartBar(), tr(context, 'Polls', 'Encuestas')),
  HomeAction.calendar => (AppIcons.navCalendar, tr(context, 'Calendar', 'Calendario')),
  HomeAction.status => (PhosphorIcons.chatCircleText(), tr(context, 'Status', 'Estado')),
  HomeAction.more => (PhosphorIcons.dotsThreeOutline(), tr(context, 'More', 'Más')),
  HomeAction.care => (PhosphorIcons.lifebuoy(), tr(context, 'Care', 'Cuidado')),
  QuickActionId.journal => (AppIcons.navJournal, tr(context, 'Journal', 'Diario')),
  QuickActionId.logMood => (AppIcons.navMood, tr(context, 'Mood', 'Ánimo')),
  QuickActionId.cycle => (AppIcons.navCycle, tr(context, 'Cycle', 'Ciclo')),
  _ => quickActionMeta(context, id),
};

/// Feature that must be on for an action to show.
const _actionFeature = <String, String>{
  HomeAction.finance: 'finance',
  HomeAction.school: 'school',
  HomeAction.polls: 'polls',
  HomeAction.notes: 'notes',
  QuickActionId.journal: 'journal',
  QuickActionId.cycle: 'cycle',
  HomeAction.sleep: 'sleep',
};

bool homeActionAvailable(WidgetRef ref, String id) {
  final f = _actionFeature[id];
  return f == null || ref.watch(featureEnabledProvider(f));
}

void runHomeAction(BuildContext context, WidgetRef ref, String id) {
  switch (id) {
    case HomeAction.notes:
      context.push(AppRoutePaths.notes);
    case HomeAction.finance:
      context.push(AppRoutePaths.finance);
    case HomeAction.headmates:
      context.push(AppRoutePaths.members);
    case HomeAction.sleep:
      context.push(AppRoutePaths.sleep);
    case HomeAction.school:
      context.push(AppRoutePaths.school);
    case HomeAction.polls:
      context.push(AppRoutePaths.polls);
    case HomeAction.calendar:
      context.push(AppRoutePaths.calendar);
    case HomeAction.status:
      context.push('/statuses');
    case HomeAction.care:
      openCare(context);
    case HomeAction.more:
      showAllActions(context, ref);
    default:
      runQuickAction(context, ref, id);
  }
}

/// The dock's actions: the saved list, else the older quick actions the
/// system picked, else the defaults.
List<String> homeDockIds(WidgetRef ref) {
  final saved = ref.watch(homeSettingsProvider).dock;
  if (saved != null) return saved;
  final legacy = ref.watch(dashboardQuickActionsProvider).value;
  if (legacy != null && legacy.isNotEmpty && legacy.join() != QuickActionId.defaults.join()) return legacy;
  return HomeAction.defaults;
}

Future<void> showAllActions(BuildContext context, WidgetRef ref) {
  final s = ref.read(homeSettingsProvider);
  return showHubActions(
    context,
    title: tr(context, 'All actions', 'Todas las acciones'),
    actions: [
      for (final id in HomeAction.builtIns)
        if (homeActionAvailableRead(ref, id))
          HubAction(homeActionMeta(context, id).$1, homeActionMeta(context, id).$2, () => runHomeAction(context, ref, id)),
      for (final sc in s.shortcuts)
        if (sc.route != null)
          HubAction(iconFor(sc.icon), sc.label, () => context.push(sc.route!)),
    ],
  );
}

bool homeActionAvailableRead(WidgetRef ref, String id) {
  final f = _actionFeature[id];
  return f == null || ref.read(featureEnabledProvider(f));
}

class HomeDock extends ConsumerWidget {
  const HomeDock({super.key, this.title, this.size = HomeSize.regular, required this.onEdit});
  final String? title;
  final String size;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(homeSettingsProvider);
    final ids = [for (final id in homeDockIds(ref)) if (homeActionAvailable(ref, id)) id];
    final tiles = <HubTile>[
      for (final id in ids)
        HubTile(
          icon: homeActionMeta(context, id).$1,
          label: homeActionMeta(context, id).$2,
          onTap: () => runHomeAction(context, ref, id),
          onLongPress: onEdit,
        ),
      for (final sc in s.shortcuts)
        if (sc.route != null)
          HubTile(icon: iconFor(sc.icon), label: sc.label, onTap: () => context.push(sc.route!), onLongPress: onEdit),
      HubTile(
        icon: homeActionMeta(context, HomeAction.more).$1,
        label: homeActionMeta(context, HomeAction.more).$2,
        onTap: () => showAllActions(context, ref),
        onLongPress: onEdit,
      ),
    ];
    final width = MediaQuery.sizeOf(context).width;
    final cols = size == HomeSize.compact ? (width > 700 ? 8 : 5) : (width > 900 ? 8 : (width > 600 ? 6 : 5));
    final shown = size == HomeSize.compact && tiles.length > cols ? [...tiles.take(cols - 1), tiles.last] : tiles;
    return HubCard(
      title: title,
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
      child: HubTileGrid(tiles: shown, columns: cols),
    );
  }
}

// ─────────────────────────── Today at a glance ───────────────────────────

class TodayGlance extends ConsumerWidget {
  const TodayGlance({super.key, this.title, this.size = HomeSize.regular});
  final String? title;
  final String size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final today = _today();
    final day = ref.watch(dailyInsightProvider(today))?.today;
    final ids = ref.watch(homeSettingsProvider).glance;

    Widget tile(IconData icon, String label, String value, VoidCallback onTap, {Widget? lead}) => HubInset(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            lead ?? Icon(icon, size: 18, color: cs.primary),
            const SizedBox(width: 6),
            Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelMedium)),
          ]),
          const SizedBox(height: 6),
          Text(value, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        ],
      ),
    );

    final tiles = <Widget>[];
    for (final id in ids) {
      switch (id) {
        case GlanceTile.sleep:
          if (!ref.watch(featureEnabledProvider('sleep'))) continue;
          tiles.add(tile(AppIcons.bedtimeOutlined, tr(context, 'Sleep', 'Sueño'),
              day?.sleep == null ? tr(context, 'Not logged', 'Sin registro') : day!.sleep!.toRoundedString(),
              () => context.push(AppRoutePaths.sleep)));
        case GlanceTile.mood:
          final m = day?.averageMood;
          tiles.add(tile(AppIcons.navMood, tr(context, 'Mood', 'Ánimo'),
              m == null ? tr(context, 'No check-in', 'Sin registro') : '${day!.checkIns} ${tr(context, day.checkIns == 1 ? 'check-in' : 'check-ins', 'registros')}',
              () => context.push(AppRoutePaths.mood),
              lead: m == null ? null : MoodFace(level: m, size: 18)));
        case GlanceTile.tasks:
          if (!ref.watch(featureEnabledProvider('habits'))) continue;
          final done = ref.watch(todayCompletionsProvider).value?.length;
          final total = ref.watch(activeHabitsProvider).value?.length;
          if (total == null || total == 0) continue;
          tiles.add(tile(PhosphorIcons.checkSquare(), tr(context, 'Habits', 'Hábitos'),
              '${done ?? 0} ${tr(context, 'done', 'hechos')}', () => context.push('/habits')));
        case GlanceTile.cycle:
          if (!ref.watch(featureEnabledProvider('cycle'))) continue;
          final c = ref.watch(cycleStatsProvider);
          if (c.currentCycleDay == null) continue;
          tiles.add(tile(AppIcons.navCycle, tr(context, 'Cycle', 'Ciclo'),
              tr(context, 'Day ${c.currentCycleDay}', 'Día ${c.currentCycleDay}'), () => context.push(AppRoutePaths.cycle)));
        case GlanceTile.events:
          final occ = ref.watch(calendarDataProvider)?.occurrencesBetween(today, today.add(const Duration(days: 1))) ?? const [];
          tiles.add(tile(AppIcons.navCalendar, tr(context, 'Events', 'Eventos'),
              occ.isEmpty ? tr(context, 'None today', 'Ninguno hoy') : '${occ.length} ${tr(context, 'today', 'hoy')}',
              () => context.push(AppRoutePaths.calendar)));
      }
    }
    if (tiles.isEmpty) return const SizedBox.shrink();
    return HubCard(
      title: title,
      icon: PhosphorIcons.sunHorizon(),
      onOpen: () => context.push(AppRoutePaths.insights),
      openLabel: tr(context, 'Insights', 'Análisis'),
      child: LayoutBuilder(
        builder: (context, c) {
          final cols = size == HomeSize.compact ? tiles.length.clamp(1, 4) : (c.maxWidth > 520 ? tiles.length.clamp(1, 5) : 2);
          final w = (c.maxWidth - (cols - 1) * 8) / cols;
          return Wrap(spacing: 8, runSpacing: 8, children: [for (final t in tiles) SizedBox(width: w, child: t)]);
        },
      ),
    );
  }
}

// ─────────────────────────────── Upcoming ───────────────────────────────

class UpcomingCard extends ConsumerWidget {
  const UpcomingCard({super.key, this.title, this.size = HomeSize.regular});
  final String? title;
  final String size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final today = _today();
    final occ = ref.watch(calendarDataProvider)?.occurrencesBetween(today, today.add(const Duration(days: 7))) ?? const [];
    final now = DateTime.now();
    final list = [for (final o in occ) if (o.isAllDay || o.start.isAfter(now.subtract(const Duration(hours: 1)))) o];
    final max = switch (size) { HomeSize.compact => 2, HomeSize.large => 8, _ => 4 };
    return HubCard(
      title: title,
      icon: AppIcons.navCalendar,
      trailing: HubRoundButton(
        icon: AppIcons.add,
        tooltip: tr(context, 'New event', 'Nuevo evento'),
        onTap: () => showEditEventSheet(context),
      ),
      onOpen: () => context.push(AppRoutePaths.calendar),
      child: list.isEmpty
          ? Text(tr(context, 'Nothing in the next 7 days.', 'Nada en los próximos 7 días.'), style: theme.textTheme.bodySmall)
          : Column(
              children: [
                for (final o in list.take(max))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: HubInset(
                      onTap: () => showEventDetailSheet(context, o),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 44,
                            child: Column(
                              children: [
                                Text(DateFormat.E(context.dateLocale).format(o.start), style: theme.textTheme.labelSmall),
                                Text('${o.start.day}', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(o.event.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall),
                          ),
                          Text(o.isAllDay ? context.l10n.calendarAllDay : context.formatTime(o.start), style: theme.textTheme.labelMedium),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

// ─────────────────────────────── Motto ───────────────────────────────

class MottoCard extends ConsumerWidget {
  const MottoCard({super.key, this.title});
  final String? title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final motto = ref.watch(homeSettingsProvider).motto.trim();
    if (motto.isEmpty) {
      return HubDashedButton(
        label: tr(context, 'Add a system motto', 'Añadir un lema'),
        icon: PhosphorIcons.quotes(),
        onTap: () => editHomeMotto(context, ref),
      );
    }
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: () => editHomeMotto(context, ref),
      child: HubCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(PhosphorIcons.quotes(PhosphorIconsStyle.fill), color: theme.colorScheme.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(motto, style: theme.textTheme.titleMedium?.copyWith(fontStyle: FontStyle.italic, height: 1.35)),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> editHomeMotto(BuildContext context, WidgetRef ref) async {
  final c = TextEditingController(text: ref.read(homeSettingsProvider).motto);
  final saved = await PrismDialog.show<bool>(
    context: context,
    title: tr(context, 'System motto', 'Lema del sistema'),
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrismTextField(controller: c, labelText: tr(ctx, 'Motto', 'Lema'), maxLines: 3, autofocus: true),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            PrismButton(label: tr(ctx, 'Cancel', 'Cancelar'), onPressed: () => Navigator.of(ctx).pop(false)),
            const SizedBox(width: 8),
            PrismButton(
              label: tr(ctx, 'Save', 'Guardar'),
              tone: PrismButtonTone.filled,
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
        ),
      ],
    ),
  );
  if (saved == true) await updateHomeSettings(ref, {'motto': c.text.trim()});
  c.dispose();
}

// ─────────────────────────────── Music ───────────────────────────────

class HomeMusicBar extends ConsumerWidget {
  const HomeMusicBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final track = ref.watch(currentTrackProvider);
    if (track == null) {
      return HubInset(
        onTap: () => context.push(AppRoutePaths.music),
        child: Row(children: [
          Icon(PhosphorIcons.musicNotes(), color: cs.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(tr(context, 'Nothing playing', 'Nada sonando'), style: theme.textTheme.bodyMedium)),
          Text(tr(context, 'Open Music', 'Abrir Música'), style: theme.textTheme.labelLarge?.copyWith(color: cs.primary)),
        ]),
      );
    }
    final playing = ref.watch(musicControllerProvider.select((s) => s.playing));
    final ctl = ref.read(musicControllerProvider.notifier);
    return HubCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              InkWell(
                onTap: () => openNowPlaying(ref),
                borderRadius: BorderRadius.circular(12),
                child: TrackArt(track: track, size: 44),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: () => openNowPlaying(ref),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall),
                      if (track.artist.isNotEmpty)
                        Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              ),
              IconButton(tooltip: tr(context, 'Previous', 'Anterior'), icon: Icon(PhosphorIcons.skipBack()), onPressed: ctl.previous),
              IconButton(
                tooltip: playing ? tr(context, 'Pause', 'Pausa') : tr(context, 'Play', 'Reproducir'),
                icon: Icon(playing ? PhosphorIcons.pause(PhosphorIconsStyle.fill) : PhosphorIcons.play(PhosphorIconsStyle.fill)),
                onPressed: ctl.toggle,
              ),
              IconButton(tooltip: tr(context, 'Next', 'Siguiente'), icon: Icon(PhosphorIcons.skipForward()), onPressed: ctl.next),
              IconButton(tooltip: tr(context, 'Queue', 'Cola'), icon: Icon(PhosphorIcons.queue()), onPressed: () => openNowPlaying(ref)),
            ],
          ),
          const _MusicProgress(),
        ],
      ),
    );
  }
}

class _MusicProgress extends ConsumerWidget {
  const _MusicProgress();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pos = ref.watch(musicPositionProvider).value ?? Duration.zero;
    final dur = ref.watch(musicControllerProvider.select((s) => s.durationMs));
    if (dur <= 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 8, 0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(value: (pos.inMilliseconds / dur).clamp(0.0, 1.0), minHeight: 4),
      ),
    );
  }
}

// ─────────────────────────────── Activity ───────────────────────────────

String activityKindLabel(BuildContext context, String k) => switch (k) {
  ActivityKind.fronting => tr(context, 'Fronting', 'Frente'),
  ActivityKind.mood => tr(context, 'Mood', 'Ánimo'),
  ActivityKind.journal => tr(context, 'Journal', 'Diario'),
  ActivityKind.notes => tr(context, 'Notes', 'Notas'),
  ActivityKind.sleep => tr(context, 'Sleep', 'Sueño'),
  ActivityKind.statuses => tr(context, 'Statuses', 'Estados'),
  ActivityKind.fitness => tr(context, 'Fitness', 'Ejercicio'),
  ActivityKind.achievements => tr(context, 'Achievements', 'Logros'),
  _ => tr(context, 'Finance', 'Finanzas'),
};

IconData activityKindIcon(String k) => switch (k) {
  ActivityKind.fronting => AppIcons.swapHoriz,
  ActivityKind.mood => AppIcons.navMood,
  ActivityKind.journal => AppIcons.navJournal,
  ActivityKind.notes => AppIcons.navNotes,
  ActivityKind.sleep => AppIcons.bedtimeOutlined,
  ActivityKind.statuses => PhosphorIcons.chatCircleText(),
  ActivityKind.fitness => PhosphorIcons.barbell(),
  ActivityKind.achievements => AppIcons.navAchievements,
  _ => PhosphorIcons.wallet(),
};

class ActivityTimelineCard extends ConsumerStatefulWidget {
  const ActivityTimelineCard({super.key, this.title, this.size = HomeSize.regular});
  final String? title;
  final String size;

  @override
  ConsumerState<ActivityTimelineCard> createState() => _ActivityTimelineCardState();
}

class _ActivityTimelineCardState extends ConsumerState<ActivityTimelineCard> {
  String? _filter;
  int _shown = 0;

  int get _page => switch (widget.size) { HomeSize.compact => 4, HomeSize.large => 15, _ => 8 };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final all = ref.watch(homeActivityProvider);
    final names = ref.watch(memberNameMapProvider);
    final kinds = {for (final a in all) a.kind}.toList()..sort((a, b) => ActivityKind.all.indexOf(a).compareTo(ActivityKind.all.indexOf(b)));
    final items = _filter == null ? all : [for (final a in all) if (a.kind == _filter) a];
    final count = (_shown == 0 ? _page : _shown).clamp(0, items.length);

    String text(ActivityItem a) {
      final who = a.memberId == null ? null : names[a.memberId];
      return switch (a.kind) {
        ActivityKind.fronting => a.ongoing
            ? tr(context, '${who ?? '?'} started fronting', '${who ?? '?'} pasó al frente')
            : tr(context, '${who ?? '?'} fronted', '${who ?? '?'} estuvo al frente'),
        ActivityKind.sleep => a.ongoing ? tr(context, 'Sleeping', 'Durmiendo') : tr(context, 'Slept', 'Durmió'),
        ActivityKind.mood => [
          tr(context, 'Mood check-in', 'Registro de ánimo'),
          if (who != null) '· $who',
          if ((a.detail ?? '').isNotEmpty) '· ${a.detail}',
        ].join(' '),
        _ => [a.title.isEmpty ? activityKindLabel(context, a.kind) : a.title, if (who != null) '· $who'].join(' '),
      };
    }

    String when(DateTime t) {
      final d = DateTime(t.year, t.month, t.day);
      final today = _today();
      final time = context.formatTime(t);
      if (d == today) return time;
      if (d == today.subtract(const Duration(days: 1))) return '${tr(context, 'Yesterday', 'Ayer')} $time';
      return '${DateFormat.MMMd(context.dateLocale).format(t)} $time';
    }

    return HubCard(
      title: widget.title,
      icon: PhosphorIcons.clockCounterClockwise(),
      onOpen: () => context.push(AppRoutePaths.systemTimeline),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (kinds.length > 1)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                PrismChip(label: tr(context, 'All', 'Todo'), selected: _filter == null, onTap: () => setState(() => _filter = null)),
                for (final k in kinds) ...[
                  const SizedBox(width: 6),
                  PrismChip(
                    label: activityKindLabel(context, k),
                    selected: _filter == k,
                    avatar: Icon(activityKindIcon(k), size: 14),
                    onTap: () => setState(() => _filter = _filter == k ? null : k),
                  ),
                ],
              ]),
            ),
          const SizedBox(height: 8),
          if (items.isEmpty)
            Text(tr(context, 'Nothing recorded in the last two weeks.', 'Nada registrado en las últimas dos semanas.'),
                style: theme.textTheme.bodySmall)
          else
            for (final a in items.take(count))
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: a.route == null ? null : () => context.push(a.route!),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      HubIconBadge(activityKindIcon(a.kind), size: 32),
                      const SizedBox(width: 10),
                      Expanded(child: Text(text(a), maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium)),
                      if (a.sensitive) ...[Icon(AppIcons.privateLock, size: 14, color: cs.onSurfaceVariant), const SizedBox(width: 4)],
                      Text(when(a.at), style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                    ],
                  ),
                ),
              ),
          if (count < items.length)
            Align(
              child: PrismButton(
                label: tr(context, 'Show more', 'Ver más'),
                density: PrismControlDensity.compact,
                onPressed: () => setState(() => _shown = count + _page),
              ),
            ),
        ],
      ),
    );
  }
}
