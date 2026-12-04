import 'package:go_router/go_router.dart';

import 'package:prism_plurality/core/features/feature_state.dart';
import 'package:prism_plurality/domain/models/member_group.dart';
import 'package:prism_plurality/features/members/groups_hub/group_card.dart';
import 'package:prism_plurality/features/members/groups_hub/group_meta.dart';
import 'package:prism_plurality/features/members/groups_hub/group_sheets.dart';
import 'package:prism_plurality/features/members/groups_hub/group_templates.dart';
import 'package:prism_plurality/features/members/providers/member_groups_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_expandable_section.dart';

/// Profile sections for a group: labels, notes, custom fields, smart rule,
/// related groups, scrapbook and settings shortcuts.
class GroupProfileExtras extends ConsumerWidget {
  const GroupProfileExtras({
    super.key,
    required this.groupId,
    required this.onOpenGroup,
  });
  final String groupId;
  final ValueChanged<String> onOpenGroup;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final meta = ref.watch(groupMetaProvider(groupId));
    final look = ref.watch(groupLookProvider(groupId));
    final hub = ref.read(groupsHubActionsProvider);
    final groups = {
      for (final g
          in ref.watch(allGroupsProvider).value ?? const <MemberGroup>[])
        g.id: g,
    };
    final accent = look.accent ?? theme.colorScheme.primary;
    final scrapbookOn = ref.watch(featureEnabledProvider('scrapbook'));

    Widget heading(String text, IconData icon, {Widget? trailing}) => Padding(
      padding: const EdgeInsets.fromLTRB(0, 18, 0, 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );

    Widget addButton(String tooltip, VoidCallback onTap) => PrismIconButton(
      icon: PhosphorIcons.plus(),
      size: 32,
      iconSize: 16,
      tooltip: tooltip,
      onPressed: onTap,
    );

    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    // Quick settings row.
    final quick = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        PrismChip(
          label: tr(context, 'Appearance', 'Apariencia'),
          selected: false,
          avatar: Icon(PhosphorIcons.palette(), size: 14),
          onTap: () => showGroupAppearance(context, groupId),
        ),
        PrismChip(
          label: meta.rule == null
              ? tr(context, 'Smart rule', 'Regla inteligente')
              : tr(
                  context,
                  'Rule: ${meta.rule!.value}',
                  'Regla: ${meta.rule!.value}',
                ),
          selected: meta.rule != null,
          avatar: Icon(PhosphorIcons.magicWand(), size: 14),
          onTap: () => showGroupRuleEditor(context, groupId),
        ),
        PrismChip(
          label: meta.pinned
              ? tr(context, 'Pinned', 'Fijado')
              : tr(context, 'Pin', 'Fijar'),
          selected: meta.pinned,
          avatar: Icon(PhosphorIcons.pushPin(), size: 14),
          onTap: () => hub.togglePinned(groupId),
        ),
        PrismChip(
          label: meta.archived
              ? tr(context, 'Archived', 'Archivado')
              : tr(context, 'Archive', 'Archivar'),
          selected: meta.archived,
          avatar: Icon(PhosphorIcons.archive(), size: 14),
          onTap: () => hub.setArchived(groupId, !meta.archived),
        ),
        PrismChip(
          label: tr(context, 'Save as template', 'Guardar como plantilla'),
          selected: false,
          avatar: Icon(PhosphorIcons.bookmarkSimple(), size: 14),
          onTap: () async {
            await ref
                .read(templateActionsProvider)
                .saveGroupAsTemplate(groupId);
            if (context.mounted) {
              PrismToast.show(
                context,
                message: tr(
                  context,
                  'Saved to My templates',
                  'Guardada en Mis plantillas',
                ),
              );
            }
          },
        ),
      ],
    );

    final labels = [...meta.labels, ...meta.tags];
    final notes = meta.notes;
    final fields = meta.customFields;
    final related = [for (final id in meta.related) ?groups[id]];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),
          quick,
          if (labels.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final l in labels)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(l, style: theme.textTheme.labelMedium),
                  ),
              ],
            ),
          ],

          const SizedBox(height: 8),
          PrismExpandableSection(
            initiallyExpanded:
                notes.isNotEmpty || fields.isNotEmpty || related.isNotEmpty,
            title: Text(
              tr(
                context,
                'Notes, details & links',
                'Notas, detalles y vínculos',
              ),
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(
              [
                tr(context, '${notes.length} notes', '${notes.length} notas'),
                tr(
                  context,
                  '${fields.length} details',
                  '${fields.length} detalles',
                ),
                tr(
                  context,
                  '${related.length} related',
                  '${related.length} relacionados',
                ),
              ].join(' · '),
              style: muted,
            ),
            children: [
              // Pinned notes.
              heading(
                tr(context, 'Pinned notes', 'Notas fijadas'),
                PhosphorIcons.pushPin(),
                trailing: addButton(
                  tr(context, 'Add note', 'Añadir nota'),
                  () async {
                    final t = await groupPromptText(
                      context,
                      tr(context, 'New note', 'Nueva nota'),
                      maxLines: 6,
                    );
                    if (t == null || t.isEmpty) return;
                    await hub.saveMeta(groupId, {
                      'notes': [
                        GroupNote(
                          '${DateTime.now().microsecondsSinceEpoch}',
                          t,
                          DateTime.now(),
                        ).toJson(),
                        for (final n in notes) n.toJson(),
                      ],
                    });
                  },
                ),
              ),
              if (notes.isEmpty)
                Text(
                  tr(context, 'No notes yet.', 'Aún no hay notas.'),
                  style: muted,
                )
              else
                for (final n in notes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: PrismSurface(
                      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              n.text,
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                          PrismIconButton(
                            icon: PhosphorIcons.pencilSimple(),
                            size: 30,
                            iconSize: 15,
                            tooltip: tr(context, 'Edit note', 'Editar nota'),
                            onPressed: () async {
                              final t = await groupPromptText(
                                context,
                                tr(context, 'Edit note', 'Editar nota'),
                                initial: n.text,
                                maxLines: 6,
                              );
                              if (t == null) return;
                              await hub.saveMeta(groupId, {
                                'notes': [
                                  for (final x in notes)
                                    if (x.id != n.id)
                                      x.toJson()
                                    else if (t.isNotEmpty)
                                      GroupNote(x.id, t, x.at).toJson(),
                                ],
                              });
                            },
                          ),
                          PrismIconButton(
                            icon: PhosphorIcons.trash(),
                            size: 30,
                            iconSize: 15,
                            tooltip: tr(context, 'Delete note', 'Borrar nota'),
                            onPressed: () => hub.saveMeta(groupId, {
                              'notes': [
                                for (final x in notes)
                                  if (x.id != n.id) x.toJson(),
                              ],
                            }),
                          ),
                        ],
                      ),
                    ),
                  ),

              // Custom fields.
              heading(
                tr(context, 'Details', 'Detalles'),
                PhosphorIcons.listBullets(),
                trailing: addButton(
                  tr(context, 'Add field', 'Añadir campo'),
                  () async {
                    final l = await groupPromptText(
                      context,
                      tr(context, 'Field name', 'Nombre del campo'),
                      hint: tr(
                        context,
                        'e.g. Meeting place',
                        'p. ej. Lugar de reunión',
                      ),
                    );
                    if (l == null || l.isEmpty || !context.mounted) return;
                    final v = await groupPromptText(context, l);
                    if (v == null) return;
                    await hub.saveMeta(groupId, {
                      'fields': [
                        for (final (a, b) in fields) {'label': a, 'value': b},
                        {'label': l, 'value': v},
                      ],
                    });
                  },
                ),
              ),
              if (fields.isEmpty)
                Text(
                  tr(
                    context,
                    'Add your own fields, like a meeting place or purpose.',
                    'Añade campos propios, como lugar de reunión o propósito.',
                  ),
                  style: muted,
                )
              else
                PrismSurface(
                  padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
                  child: Column(
                    children: [
                      for (var i = 0; i < fields.length; i++)
                        Row(
                          children: [
                            SizedBox(
                              width: 120,
                              child: Text(
                                fields[i].$1,
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            Expanded(child: Text(fields[i].$2)),
                            PrismIconButton(
                              icon: PhosphorIcons.pencilSimple(),
                              size: 30,
                              iconSize: 15,
                              tooltip: tr(context, 'Edit', 'Editar'),
                              onPressed: () async {
                                final v = await groupPromptText(
                                  context,
                                  fields[i].$1,
                                  initial: fields[i].$2,
                                );
                                if (v == null) return;
                                await hub.saveMeta(groupId, {
                                  'fields': [
                                    for (var j = 0; j < fields.length; j++)
                                      {
                                        'label': fields[j].$1,
                                        'value': j == i ? v : fields[j].$2,
                                      },
                                  ],
                                });
                              },
                            ),
                            PrismIconButton(
                              icon: PhosphorIcons.x(),
                              size: 30,
                              iconSize: 15,
                              tooltip: tr(context, 'Remove', 'Quitar'),
                              onPressed: () => hub.saveMeta(groupId, {
                                'fields': [
                                  for (var j = 0; j < fields.length; j++)
                                    if (j != i)
                                      {
                                        'label': fields[j].$1,
                                        'value': fields[j].$2,
                                      },
                                ],
                              }),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),

              // Related groups.
              heading(
                tr(context, 'Related groups', 'Grupos relacionados'),
                PhosphorIcons.linkSimple(),
                trailing: addButton(
                  tr(context, 'Link a group', 'Vincular grupo'),
                  () async {
                    final id = await pickGroup(
                      context,
                      ref,
                      title: tr(context, 'Related group', 'Grupo relacionado'),
                      exclude: {groupId, ...meta.related},
                    );
                    if (id == null) return;
                    await hub.saveMeta(groupId, {
                      'related': [...meta.related, id],
                    });
                    // Keep the link two-way.
                    final other = ref.read(groupMetaProvider(id));
                    if (!other.related.contains(groupId)) {
                      await hub.saveMeta(id, {
                        'related': [...other.related, groupId],
                      });
                    }
                  },
                ),
              ),
              if (related.isEmpty)
                Text(
                  tr(context, 'None linked.', 'Ninguno vinculado.'),
                  style: muted,
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final g in related)
                      PrismSurface(
                        padding: const EdgeInsets.fromLTRB(6, 4, 2, 4),
                        onTap: () => onOpenGroup(g.id),
                        semanticLabel: g.name,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GroupIcon(group: g, size: 24),
                            const SizedBox(width: 6),
                            Text(g.name),
                            PrismIconButton(
                              icon: PhosphorIcons.x(),
                              size: 26,
                              iconSize: 12,
                              tooltip: tr(context, 'Unlink', 'Desvincular'),
                              onPressed: () async {
                                await hub.saveMeta(groupId, {
                                  'related': [...meta.related]..remove(g.id),
                                });
                                final other = ref.read(groupMetaProvider(g.id));
                                await hub.saveMeta(g.id, {
                                  'related': [...other.related]
                                    ..remove(groupId),
                                });
                              },
                            ),
                          ],
                        ),
                      ),
                  ],
                ),

              // Shared scrapbook.
              if (scrapbookOn) ...[
                heading(
                  tr(context, 'Shared scrapbook', 'Álbum compartido'),
                  PhosphorIcons.bookOpen(),
                ),
                _ScrapbookRow(
                  groupId: groupId,
                  groupName: groups[groupId]?.name ?? '',
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class _ScrapbookRow extends ConsumerWidget {
  const _ScrapbookRow({required this.groupId, required this.groupName});
  final String groupId;
  final String groupName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meta = ref.watch(groupMetaProvider(groupId));
    final books =
        ref.watch(trackerKindProvider(TrackerKind.scrapBook)).value ??
        const <TrackerRecord>[];
    final book = books.where((b) => b.id == meta.scrapbook).firstOrNull;
    if (book != null) {
      return PrismSurface(
        onTap: () => context.push('/scrapbook/book/${book.id}'),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        semanticLabel: book.title.isEmpty ? groupName : book.title,
        child: Row(
          children: [
            Text(
              book.str('emoji') ?? '📔',
              style: const TextStyle(fontSize: 22),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(book.title.isEmpty ? groupName : book.title)),
            Icon(PhosphorIcons.caretRight(), size: 14),
          ],
        ),
      );
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: PrismButton(
        label: tr(
          context,
          'Start a group scrapbook',
          'Crear un álbum del grupo',
        ),
        icon: PhosphorIcons.plus(),
        density: PrismControlDensity.compact,
        onPressed: () async {
          final g = ref
              .read(allGroupsProvider)
              .value
              ?.where((x) => x.id == groupId)
              .firstOrNull;
          final members =
              ref.read(groupDirectMembersProvider)[groupId] ?? const <String>{};
          final rec = await ref
              .read(trackerNotifierProvider.notifier)
              .create(
                kind: TrackerKind.scrapBook,
                title: groupName,
                fields: {
                  'theme': 'classic',
                  'font': 'serif',
                  'pattern': 'paper',
                  'emoji': g?.emoji ?? '📔',
                  'contributors': members.toList(),
                  'for': 'group',
                },
              );
          await ref.read(groupsHubActionsProvider).saveMeta(groupId, {
            'scrapbook': rec.id,
          });
          if (context.mounted) {
            await context.push('/scrapbook/book/${rec.id}');
          }
        },
      ),
    );
  }
}

/// Header banner + custom icon/font for the group profile. Null when the
/// group has no banner.
class GroupProfileBanner extends ConsumerWidget {
  const GroupProfileBanner({super.key, required this.groupId});
  final String groupId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final look = ref.watch(groupLookProvider(groupId));
    if (look.banner == null) return const SizedBox.shrink();
    return GroupBanner(
      id: look.banner!,
      height: (look.bannerHeight * 1.6).clamp(80, 220),
      align: look.bannerAlign,
      opacity: look.bannerOpacity,
    );
  }
}
