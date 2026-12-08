import 'package:prism_plurality/features/chat/chat_plus/chat_activities.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_capsule_handover.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_expressions.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_studio_view.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_schedule_view.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_tools.dart';
import 'package:prism_plurality/features/cozy/views/mailbox_view.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Mailboxes as a page of its own, reachable from chat.
class MailboxesScreen extends StatelessWidget {
  const MailboxesScreen({super.key});
  @override
  Widget build(BuildContext context) => PrismPageScaffold(
    topBar: PrismTopBar(
      title: tr(context, 'Mailboxes', 'Buzones'),
      showBackButton: true,
    ),
    body: const MailboxView(),
  );
}

void _push(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

bool _registered = false;

/// Adds scheduling, capsules, handovers and letters to the Tools menu and
/// registers their card renderers. Safe to call more than once.
void registerChatPlusTools() {
  registerCapsuleHandoverRenderers();
  registerChatActivities();
  registerChatExpressions();
  registerChatStudioTools();
  if (_registered) return;
  _registered = true;
  extraChatTools.addAll([
    ChatTool(
      id: 'sched.new',
      category: ToolCategory.planning,
      en: 'Schedule message',
      es: 'Programar mensaje',
      icon: Icons.schedule_send_outlined,
      run: (c) => showScheduleEditor(
        c.context,
        conversationId: c.conversationId,
        authorId: c.authorId,
      ),
    ),
    ChatTool(
      id: 'sched.list',
      category: ToolCategory.planning,
      en: 'Scheduled messages',
      es: 'Mensajes programados',
      icon: Icons.pending_actions_outlined,
      needsAuthor: false,
      run: (c) async => _push(
        c.context,
        ScheduledMessagesScreen(conversationId: c.conversationId),
      ),
    ),
    ChatTool(
      id: 'capsule',
      category: ToolCategory.creativity,
      en: 'Time capsule',
      es: 'Cápsula del tiempo',
      icon: Icons.hourglass_bottom_outlined,
      run: composeTimeCapsule,
    ),
    ChatTool(
      id: 'handover',
      category: ToolCategory.prism,
      en: 'Fronting handover',
      es: 'Relevo de frente',
      icon: Icons.swap_horiz,
      run: composeHandover,
    ),
    ChatTool(
      id: 'handover.history',
      category: ToolCategory.prism,
      en: 'Handover history',
      es: 'Historial de relevos',
      icon: Icons.history,
      needsAuthor: false,
      run: (c) async => _push(c.context, const HandoverHistoryScreen()),
    ),
    ChatTool(
      id: 'letter',
      category: ToolCategory.communication,
      en: 'Write a letter',
      es: 'Escribir una carta',
      icon: Icons.mail_outline,
      run: (c) => composeLetter(c.context, c.ref, from: c.authorId),
    ),
    ChatTool(
      id: 'mailboxes',
      category: ToolCategory.communication,
      en: 'Mailboxes',
      es: 'Buzones',
      icon: Icons.markunread_mailbox_outlined,
      needsAuthor: false,
      run: (c) async => _push(c.context, const MailboxesScreen()),
    ),
  ]);
}
