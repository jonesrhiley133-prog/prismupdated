import 'package:prism_plurality/shared/widgets/prism_reveal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_capsule_handover.dart'
    show HandoverHistoryScreen;
import 'package:prism_plurality/features/chat/chat_plus/chat_plus_tools.dart'
    show MailboxesScreen;
import 'package:prism_plurality/features/chat/chat_plus/chat_schedule_view.dart'
    show ScheduledMessagesScreen;

import 'package:prism_plurality/features/chat/chat_plus/chat_threads_view.dart'
    show MessageCollectionsScreen;
import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/core/sync/prism_sync_providers.dart';
import 'package:prism_plurality/domain/models/system_settings.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_plus_views.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_look_view.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_studio_view.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_plus_data.dart';
import 'package:prism_plurality/features/chat/providers/chat_providers.dart';
import 'package:prism_plurality/features/chat/widgets/chat_formatting_guide.dart';
import 'package:prism_plurality/features/media_hub/views/emoji_studio_screen.dart';
import 'package:prism_plurality/shared/l10n/tr.dart';
import 'package:prism_plurality/features/chat/providers/klipy_providers.dart';
import 'package:prism_plurality/features/chat/widgets/gif_consent_dialog.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/settings/providers/settings_providers.dart';
import 'package:prism_plurality/features/settings/providers/terminology_provider.dart';
import 'package:prism_plurality/shared/widgets/app_shell.dart';
import 'package:prism_plurality/shared/widgets/prism_list_row.dart';
import 'package:prism_plurality/shared/widgets/prism_page_scaffold.dart';
import 'package:prism_plurality/shared/widgets/prism_section.dart';
import 'package:prism_plurality/shared/widgets/prism_grouped_section_card.dart';
import 'package:prism_plurality/shared/widgets/prism_dialog.dart';
import 'package:prism_plurality/shared/widgets/prism_switch_row.dart';
import 'package:prism_plurality/shared/widgets/prism_top_bar.dart';
import 'package:prism_plurality/shared/widgets/prism_toast.dart';
import 'package:prism_plurality/shared/theme/app_icons.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';

/// Settings subview for the Chat feature.
class ChatFeatureSettingsScreen extends ConsumerWidget {
  const ChatFeatureSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chatEnabled = ref.watch(chatEnabledProvider);
    final chatLogsFront = ref.watch(chatLogsFrontProvider);
    final useProxyTagsForAuthoring =
        ref
            .watch(useProxyTagsForAuthoringProvider)
            .whenOrNull(data: (v) => v) ??
        false;
    final gifConfigAsync = ref.watch(gifServiceConfigProvider);
    final gifConfig = gifConfigAsync.asData?.value;
    final gifConsentState = ref.watch(gifConsentStateProvider);
    final syncEnabled = ref.watch(syncEnabledProvider);
    final voiceNotesEnabled = ref.watch(voiceNotesEnabledProvider);
    final theme = Theme.of(context);
    final terms = watchFullTerminology(context, ref);
    final speakingAs = ref.watch(speakingAsProvider);
    final badgePrefs = ref.watch(chatBadgePreferencesProvider);
    final isMentionsOnly =
        speakingAs != null && badgePrefs[speakingAs] == 'mentions_only';
    final memberName = speakingAs == null
        ? null
        : ref
              .watch(activeMemberByIdProvider(speakingAs))
              .whenOrNull(data: (m) => m?.name);
    final gifAvailable = gifConfig?.enabled == true;
    final gifConfigLoading =
        gifConfigAsync.isLoading && !gifConfigAsync.hasValue;
    final gifConsentSubtitle = !syncEnabled
        ? context.l10n.featureChatGifSearchSyncRequiredSubtitle
        : gifConfigLoading
        ? context.l10n.loading
        : !gifAvailable
        ? context.l10n.chatGifsLoadFailed
        : switch (gifConsentState) {
            GifConsentState.unknown =>
              context.l10n.featureChatGifSearchUndecidedSubtitle,
            GifConsentState.enabled =>
              context.l10n.featureChatGifSearchEnabledSubtitle,
            GifConsentState.declined =>
              context.l10n.featureChatGifSearchDeclinedSubtitle,
          };

    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: context.l10n.featureChatTitle,
        showBackButton: true,
      ),
      bodyPadding: EdgeInsets.zero,
      body: ListView(
        padding: EdgeInsets.only(bottom: NavBarInset.of(context)),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
            child: Text(
              context.l10n.featureChatDescription(
                terms.pluralLower,
                terms.systemSingularLower,
              ),
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          PrismSection(
            title: context.l10n.featureChatGeneral,
            child: PrismGroupedSectionCard(
              child: PrismSwitchRow(
                icon: AppIcons.chatOutlined,
                iconColor: Colors.blue,
                title: context.l10n.featureChatEnable,
                subtitle: context.l10n.featureChatEnableSubtitle(
                  terms.pluralLower,
                  terms.systemSingularLower,
                ),
                value: chatEnabled,
                onChanged: (value) => ref
                    .read(settingsNotifierProvider.notifier)
                    .updateFeatureToggle(chatEnabled: value),
              ),
            ),
          ),
          PrismReveal(open: chatEnabled, child: PrismSection(
              title: context.l10n.featureChatOptions,
              child: PrismGroupedSectionCard(
                child: Column(
                  children: [
                    PrismSwitchRow(
                      icon: AppIcons.swapHorizRounded,
                      iconColor: Colors.blue,
                      title: context.l10n.featureChatLogFront,
                      subtitle: context.l10n.featureChatLogFrontSubtitle,
                      value: chatLogsFront,
                      onChanged: (value) => ref
                          .read(settingsNotifierProvider.notifier)
                          .updateChatLogsFront(value),
                    ),
                    PrismSwitchRow(
                      icon: AppIcons.editOutlined,
                      iconColor: Colors.blue,
                      title: context.l10n.featureChatProxyTagAuthoring,
                      subtitle: context.l10n
                          .featureChatProxyTagAuthoringSubtitle(
                            terms.singularLower,
                          ),
                      value: useProxyTagsForAuthoring,
                      onChanged: (value) => ref
                          .read(useProxyTagsForAuthoringProvider.notifier)
                          .set(value),
                    ),
                    PrismListRow(
                      leading: Icon(AppIcons.gif, color: Colors.deepPurple),
                      title: Text(context.l10n.featureChatGifSearch),
                      subtitle: Text(gifConsentSubtitle),
                      showChevron: true,
                      onTap: () async {
                        if (!syncEnabled) {
                          await _showSyncRequiredDialog(context);
                          return;
                        }
                        if (gifConfigLoading) {
                          PrismToast.show(
                            context,
                            message: context.l10n.loading,
                          );
                          return;
                        }
                        if (!gifAvailable) {
                          PrismToast.error(
                            context,
                            message: context.l10n.chatGifsLoadFailed,
                          );
                          return;
                        }
                        final accepted = await GifConsentDialog.show(context);
                        if (!context.mounted) return;
                        await ref
                            .read(settingsNotifierProvider.notifier)
                            .updateGifConsentState(
                              accepted
                                  ? GifConsentState.enabled
                                  : GifConsentState.declined,
                            );
                      },
                    ),
                    PrismSwitchRow(
                      icon: AppIcons.microphone,
                      iconColor: Theme.of(context).colorScheme.primary,
                      title: context.l10n.featureChatVoiceNotes,
                      subtitle: context.l10n.featureChatVoiceNotesSubtitle,
                      value: voiceNotesEnabled,
                      onChanged: (value) => ref
                          .read(settingsNotifierProvider.notifier)
                          .updateVoiceNotesEnabled(value),
                    ),
                    PrismSwitchRow(
                      icon: Icons.drafts_outlined,
                      iconColor: Theme.of(context).colorScheme.primary,
                      title: tr(
                        context,
                        'Separate drafts per sender',
                        'Borradores separados por remitente',
                      ),
                      subtitle: tr(
                        context,
                        'Switching who is speaking keeps each one’s unsent message',
                        'Cambiar quién habla guarda el mensaje sin enviar de cada uno',
                      ),
                      value: ref.watch(chatPlusSettingsProvider).senderDrafts,
                      onChanged: (v) => ref
                          .read(chatPlusActionsProvider)
                          .saveSettings({'senderDrafts': v}),
                    ),
                  ],
                ),
              ),
            )),
          PrismReveal(open: chatEnabled, child: PrismSection(
              title: tr(context, 'Messages & data', 'Mensajes y datos'),
              child: PrismGroupedSectionCard(
                child: Column(
                  children: [
                    PrismListRow(
                      leading: const Icon(Icons.format_bold_rounded),
                      title: Text(tr(context, 'Formatting guide', 'Guía de formato')),
                      subtitle: Text(
                        tr(
                          context,
                          'Bold, italics, spoilers, lists, quotes and more: what to type in any chat',
                          'Negrita, cursiva, spoilers, listas, citas y más: qué escribir en cualquier chat',
                        ),
                      ),
                      showChevron: true,
                      onTap: () => showChatFormattingGuide(context),
                    ),
                    PrismListRow(
                      leading: const Icon(Icons.palette_outlined),
                      title: Text(
                        tr(context, 'Chat appearance', 'Apariencia del chat'),
                      ),
                      subtitle: Text(
                        tr(
                          context,
                          'Presets, bubbles, text and backgrounds — Prism Default until you change it',
                          'Estilos, burbujas, texto y fondos: Prism por defecto hasta que lo cambies',
                        ),
                      ),
                      showChevron: true,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ChatAppearanceScreen(),
                        ),
                      ),
                    ),
                    PrismListRow(
                      leading: const Icon(Icons.dashboard_customize_outlined),
                      title: Text(
                        tr(
                          context,
                          'Conversation templates',
                          'Plantillas de conversación',
                        ),
                      ),
                      subtitle: Text(
                        tr(
                          context,
                          'Reusable setups: type, tools, look and guidelines',
                          'Configuraciones reutilizables: tipo, herramientas, aspecto y normas',
                        ),
                      ),
                      showChevron: true,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ChatTemplatesScreen(),
                        ),
                      ),
                    ),
                    PrismListRow(
                      leading: const Icon(Icons.bookmark_outline),
                      title: Text(
                        tr(context, 'Saved messages', 'Mensajes guardados'),
                      ),
                      subtitle: Text(
                        tr(
                          context,
                          'Saved, pinned, bookmarked and timed messages',
                          'Mensajes guardados, fijados, marcados y temporales',
                        ),
                      ),
                      showChevron: true,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const SavedMessagesScreen(),
                        ),
                      ),
                    ),
                    PrismListRow(
                      leading: const Icon(Icons.collections_bookmark_outlined),
                      title: Text(
                        tr(
                          context,
                          'Collections & reminders',
                          'Colecciones y recordatorios',
                        ),
                      ),
                      subtitle: Text(
                        tr(
                          context,
                          'Message collections and message reminders',
                          'Colecciones y recordatorios de mensajes',
                        ),
                      ),
                      showChevron: true,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const MessageCollectionsScreen(),
                        ),
                      ),
                    ),
                    PrismListRow(
                      leading: const Icon(Icons.schedule_send_outlined),
                      title: Text(
                        tr(
                          context,
                          'Scheduled messages',
                          'Mensajes programados',
                        ),
                      ),
                      subtitle: Text(
                        tr(
                          context,
                          'Pending, delivered, canceled and failed',
                          'Pendientes, enviados, cancelados y fallidos',
                        ),
                      ),
                      showChevron: true,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ScheduledMessagesScreen(),
                        ),
                      ),
                    ),
                    PrismListRow(
                      leading: const Icon(Icons.swap_horiz),
                      title: Text(tr(context, 'Handovers', 'Relevos')),
                      subtitle: Text(
                        tr(
                          context,
                          'Notes left for whoever fronts next',
                          'Notas para quien esté al frente después',
                        ),
                      ),
                      showChevron: true,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const HandoverHistoryScreen(),
                        ),
                      ),
                    ),
                    PrismListRow(
                      leading: const Icon(Icons.markunread_mailbox_outlined),
                      title: Text(tr(context, 'Mailboxes', 'Buzones')),
                      subtitle: Text(
                        tr(
                          context,
                          'Letters between headmates',
                          'Cartas entre miembros',
                        ),
                      ),
                      showChevron: true,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const MailboxesScreen(),
                        ),
                      ),
                    ),
                    PrismListRow(
                      leading: const Icon(Icons.emoji_emotions_outlined),
                      title: Text(
                        tr(
                          context,
                          'Emojis, stickers & reactions',
                          'Emojis, stickers y reacciones',
                        ),
                      ),
                      showChevron: true,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const EmojiStudioScreen(),
                        ),
                      ),
                    ),
                    PrismListRow(
                      leading: const Icon(Icons.storage_outlined),
                      title: Text(
                        tr(
                          context,
                          'Chat storage & data',
                          'Almacenamiento y datos del chat',
                        ),
                      ),
                      subtitle: Text(
                        tr(
                          context,
                          'Space used and exports',
                          'Espacio usado y exportaciones',
                        ),
                      ),
                      showChevron: true,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ChatStorageScreen(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )),
          if (chatEnabled && speakingAs != null)
            PrismSection(
              title: context.l10n.notificationsChatSection,
              child: PrismGroupedSectionCard(
                child: PrismSwitchRow(
                  icon: AppIcons.markChatUnreadOutlined,
                  iconColor: Colors.blue,
                  title: context.l10n.notificationsBadgeAllMessages,
                  subtitle: isMentionsOnly
                      ? context.l10n.notificationsBadgeMentionsOnly(
                          memberName ?? terms.singularLower,
                        )
                      : context.l10n.notificationsBadgeAllFor(
                          memberName ?? terms.singularLower,
                        ),
                  value: !isMentionsOnly,
                  onChanged: (value) {
                    final newPrefs = Map<String, String>.from(badgePrefs);
                    if (value) {
                      newPrefs.remove(speakingAs);
                    } else {
                      newPrefs[speakingAs] = 'mentions_only';
                    }
                    ref
                        .read(settingsNotifierProvider.notifier)
                        .updateChatBadgePreferences(newPrefs);
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

Future<void> _showSyncRequiredDialog(BuildContext context) async {
  final l10n = context.l10n;
  final goToSetup = await PrismDialog.confirm(
    context: context,
    title: l10n.featureChatGifSearchSyncRequiredDialogTitle,
    message: l10n.featureChatGifSearchSyncRequiredDialogBody,
    cancelLabel: l10n.cancel,
    confirmLabel: l10n.featureChatGifSearchSyncRequiredDialogAction,
  );
  if (goToSetup == true && context.mounted) {
    await context.push(AppRoutePaths.syncSetup);
  }
}
