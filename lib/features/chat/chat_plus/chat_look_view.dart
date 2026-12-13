import 'package:prism_plurality/shared/widgets/section_switcher.dart';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:prism_plurality/domain/models/models.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_look_apply.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_plus_data.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_studio_data.dart';
import 'package:prism_plurality/features/experiences/color_sheet.dart';
import 'package:prism_plurality/features/media_hub/media_data.dart';
import 'package:prism_plurality/features/media_hub/views/media_picker.dart';
import 'package:prism_plurality/features/media_hub/views/media_widgets.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/fonts/font_browser.dart';
import 'package:prism_plurality/shared/fonts/prism_fonts.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/member_avatar.dart';

// ── Background ───────────────────────────────────────────────────────────────

/// Paints a look's conversation background behind [child]. With no
/// background set it returns [child] untouched, so the app background
/// still shows through.
class ChatBackground extends ConsumerWidget {
  const ChatBackground({super.key, required this.look, required this.child});
  final ChatLook look;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = look.bgType;
    if (type == null || type == 'none') return child;
    final cs = Theme.of(context).colorScheme;
    final c1 = Color(look.bgColor ?? cs.surfaceContainerLow.toARGB32());
    final c2 = Color(look.bgColor2 ?? cs.primaryContainer.toARGB32());
    final opacity = (look.bgOpacity ?? 1).clamp(0.0, 1.0);
    Widget layer;
    switch (type) {
      case 'gradient':
        layer = DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [c1, c2],
            ),
          ),
        );
      case 'pattern':
        layer = CustomPaint(
          painter: _PatternPainter(
            look.pattern ?? 'dots',
            background: look.bgColor == null ? null : c1,
            ink: cs.onSurface.withValues(alpha: 0.07),
          ),
        );
      case 'image':
        final src = look.bgImage;
        final e = src == null ? null : ref.watch(mediaBySrcProvider)[src];
        layer = e == null
            ? const SizedBox.shrink()
            : LayoutBuilder(
                builder: (_, box) {
                  final side = math.max(box.maxWidth, box.maxHeight);
                  return ClipRect(
                    child: OverflowBox(
                      maxWidth: side,
                      maxHeight: side,
                      child: MediaThumb(
                        entry: e,
                        size: side,
                        radius: 0,
                        showType: false,
                      ),
                    ),
                  );
                },
              );
        final blur = look.bgBlur ?? 0;
        if (blur > 0) {
          layer = ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
            child: layer,
          );
        }
      default:
        layer = ColoredBox(color: c1);
    }
    final dim = (look.bgDim ?? 0).clamp(0.0, 0.9);
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: Opacity(
              opacity: opacity,
              child: dim > 0
                  ? Stack(
                      fit: StackFit.expand,
                      children: [
                        layer,
                        ColoredBox(color: cs.surface.withValues(alpha: dim)),
                      ],
                    )
                  : layer,
            ),
          ),
        ),
        child,
      ],
    );
  }
}

const chatPatterns = <(String, String, String)>[
  ('dots', 'Dots', 'Puntos'),
  ('lines', 'Lines', 'Líneas'),
  ('grid', 'Grid', 'Cuadrícula'),
  ('diagonal', 'Diagonal', 'Diagonal'),
  ('waves', 'Waves', 'Ondas'),
];

class _PatternPainter extends CustomPainter {
  _PatternPainter(this.kind, {required this.ink, this.background});
  final String kind;
  final Color ink;
  final Color? background;

  @override
  void paint(Canvas canvas, Size size) {
    if (background != null) {
      canvas.drawRect(Offset.zero & size, Paint()..color = background!);
    }
    final p = Paint()
      ..color = ink
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    const step = 22.0;
    switch (kind) {
      case 'lines':
        for (var y = step; y < size.height; y += step) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
        }
      case 'grid':
        for (var y = step; y < size.height; y += step) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
        }
        for (var x = step; x < size.width; x += step) {
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
        }
      case 'diagonal':
        for (var x = -size.height; x < size.width; x += step) {
          canvas.drawLine(
            Offset(x, size.height),
            Offset(x + size.height, 0),
            p,
          );
        }
      case 'waves':
        for (var y = step; y < size.height + step; y += step * 1.5) {
          final path = Path()..moveTo(0, y);
          for (var x = 0.0; x <= size.width; x += 4) {
            path.lineTo(x, y + math.sin(x / 18) * 4);
          }
          canvas.drawPath(path, p);
        }
      default:
        p.style = PaintingStyle.fill;
        for (var y = step / 2; y < size.height; y += step) {
          for (var x = step / 2; x < size.width; x += step) {
            canvas.drawCircle(Offset(x, y), 1.4, p);
          }
        }
    }
  }

  @override
  bool shouldRepaint(_PatternPainter old) =>
      old.kind != kind || old.ink != ink || old.background != background;
}

// ── Preview ──────────────────────────────────────────────────────────────────

/// A few sample messages drawn with the same [BubbleStyle] the real chat
/// uses, so the preview matches what the conversation will look like.
class ChatLookPreview extends StatelessWidget {
  const ChatLookPreview({super.key, required this.look, this.height = 250});
  final ChatLook look;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final samples = <(String, String, Color, bool, String)>[
      (
        'Rowan',
        '🌿',
        const Color(0xFF4CAF50),
        false,
        tr(
          context,
          'Morning! Did anyone water the plants?',
          '¡Buenos días! ¿Alguien regó las plantas?',
        ),
      ),
      (
        'Sky',
        '☁️',
        const Color(0xFF42A5F5),
        true,
        tr(
          context,
          'Yes, before breakfast. The basil looks happier already.',
          'Sí, antes del desayuno. La albahaca ya se ve más feliz.',
        ),
      ),
      (
        'Rowan',
        '🌿',
        const Color(0xFF4CAF50),
        false,
        tr(context, 'Thank you 💚', 'Gracias 💚'),
      ),
    ];
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          border: Border.all(color: theme.colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(16),
        ),
        child: ChatBackground(
          look: look,
          child: ListView(
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            children: [
              for (var i = 0; i < samples.length; i++)
                _PreviewMessage(
                  look: look,
                  name: samples[i].$1,
                  emoji: samples[i].$2,
                  color: samples[i].$3,
                  mine: samples[i].$4,
                  text: samples[i].$5,
                  showAuthor: i == 0 || samples[i - 1].$1 != samples[i].$1,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PreviewMessage extends StatelessWidget {
  const _PreviewMessage({
    required this.look,
    required this.name,
    required this.emoji,
    required this.color,
    required this.mine,
    required this.text,
    required this.showAuthor,
  });
  final ChatLook look;
  final String name;
  final String emoji;
  final Color color;
  final bool mine;
  final String text;
  final bool showAuthor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bs = BubbleStyle.of(
      look,
      theme: theme,
      mine: mine,
      authorColor: color,
    );
    final textColor = bs.textColor ?? theme.colorScheme.onSurface;
    final meta =
        bs.textColor?.withValues(alpha: 0.75) ??
        theme.colorScheme.onSurfaceVariant;
    final top = bs.spacing != null
        ? (showAuthor ? 8.0 + bs.spacing! : bs.spacing!)
        : (showAuthor ? 16.0 : 4.0);
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (bs.showAvatars)
            SizedBox(
              width: bs.avatarSize,
              child: showAuthor
                  ? MemberAvatar(
                      emoji: emoji,
                      memberName: name,
                      customColorEnabled: true,
                      customColorHex:
                          '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}',
                      size: bs.avatarSize,
                    )
                  : null,
            ),
          if (bs.showAvatars) const SizedBox(width: 12),
          Flexible(
            child: bs.wrap(
              context,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showAuthor && (bs.showNames || bs.showTimestamps))
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (bs.showNames)
                          Text(
                            name,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: bs.hasBubble ? textColor : color,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        if (bs.showNames && bs.showTimestamps)
                          const SizedBox(width: 8),
                        if (bs.showTimestamps)
                          Text(
                            '9:41',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: meta,
                            ),
                          ),
                      ],
                    ),
                  Text(
                    text,
                    style: bs.text(
                      theme.textTheme.bodyMedium!.copyWith(color: textColor),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Editor ───────────────────────────────────────────────────────────────────

/// Edits a look (preset + tweaks). Used for the global chat look, one
/// conversation, and one sender. [onChanged] receives the full new look
/// map and preset id; an empty map with a null preset means "inherit".
class ChatAppearanceEditor extends ConsumerWidget {
  const ChatAppearanceEditor({
    super.key,
    required this.look,
    required this.presetId,
    required this.onChanged,
    this.inherited = const ChatLook({}),
    this.showPresets = true,
    this.showBackground = true,
  });

  /// This layer's own tweaks.
  final Map<String, dynamic> look;
  final String? presetId;

  /// What the layers underneath already set, for the preview.
  final ChatLook inherited;
  final bool showPresets;
  final bool showBackground;
  final void Function(Map<String, Object?> look, String? presetId) onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = Localizations.localeOf(context).languageCode == 'es';
    final presets = ref.watch(chatPresetsProvider(es));
    final preset = presets.where((p) => p.id == presetId).firstOrNull;
    final effective = inherited
        .merge(preset?.look ?? const ChatLook({}))
        .merge(ChatLook(look));
    final theme = Theme.of(context);

    void set(String k, Object? v) {
      final next = <String, Object?>{...look};
      v == null ? next.remove(k) : next[k] = v;
      onChanged(next, presetId);
    }

    Widget header(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 6),
      child: Text(
        t,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );

    Widget slider(
      String k,
      String label,
      double min,
      double max,
      double fallback, {
      int? divisions,
      String Function(double)? fmt,
    }) {
      final v = (effective.f[k] as num?)?.toDouble();
      final shown = (v ?? fallback).clamp(min, max);
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: [
            SizedBox(
              width: 112,
              child: Text(label, style: theme.textTheme.bodyMedium),
            ),
            Expanded(
              child: Slider(
                value: shown,
                min: min,
                max: max,
                divisions: divisions,
                onChanged: (x) => set(k, double.parse(x.toStringAsFixed(2))),
              ),
            ),
            SizedBox(
              width: 44,
              child: Text(
                v == null
                    ? tr(context, 'Auto', 'Auto')
                    : (fmt?.call(shown) ?? shown.toStringAsFixed(0)),
                textAlign: TextAlign.end,
                style: theme.textTheme.labelSmall,
              ),
            ),
            if (look.containsKey(k))
              PrismIconButton(
                icon: Icons.restart_alt,
                tooltip: tr(context, 'Reset', 'Restablecer'),
                onPressed: () => set(k, null),
              )
            else
              const SizedBox(width: 40),
          ],
        ),
      );
    }

    Widget toggle(String k, String label, bool fallback) => PrismSwitchRow(
      title: label,
      value: effective.f[k] as bool? ?? fallback,
      onChanged: (v) => set(k, v),
    );

    Widget colorRow(String k, String label) {
      final c = effective.f[k] as num?;
      return PrismListRow(
        leading: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: c == null ? null : Color(c.toInt()),
            shape: BoxShape.circle,
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: c == null ? const Icon(Icons.auto_awesome, size: 14) : null,
        ),
        title: Text(label),
        subtitle: c == null ? Text(tr(context, 'Theme', 'Tema')) : null,
        trailing: look.containsKey(k)
            ? PrismIconButton(
                icon: Icons.close,
                tooltip: tr(context, 'Reset', 'Restablecer'),
                onPressed: () => set(k, null),
              )
            : null,
        onTap: () async {
          final picked = await showPrismColorPicker(
            context: context,
            initial: c == null
                ? theme.colorScheme.primaryContainer
                : Color(c.toInt()),
            title: label,
          );
          if (picked != null) set(k, picked.toARGB32());
        },
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChatLookPreview(look: effective),
        if (showPresets) ...[
          header(tr(context, 'Presets', 'Estilos')),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PrismChip(
                label: tr(context, 'Inherit', 'Heredar'),
                selected: presetId == null,
                onTap: () => onChanged({...look}, null),
              ),
              for (final p in presets)
                PrismChip(
                  label: p.name,
                  selected: p.id == presetId,
                  onTap: () => onChanged({...look}, p.id),
                ),
            ],
          ),
        ],
        header(tr(context, 'Messages', 'Mensajes')),
        colorRow(
          'inColor',
          tr(context, 'Others’ messages', 'Mensajes de otros'),
        ),
        colorRow('outColor', tr(context, 'Your messages', 'Tus mensajes')),
        toggle(
          'alterColors',
          tr(
            context,
            'Tint by sender colour',
            'Teñir con el color de quien escribe',
          ),
          false,
        ),
        slider('radius', tr(context, 'Roundness', 'Redondez'), 0, 28, 14),
        slider('padding', tr(context, 'Padding', 'Relleno'), 2, 20, 10),
        slider(
          'opacity',
          tr(context, 'Opacity', 'Opacidad'),
          0.1,
          1,
          1,
          fmt: (v) => '${(v * 100).round()}%',
        ),
        slider(
          'border',
          tr(context, 'Border', 'Borde'),
          0,
          3,
          0,
          fmt: (v) => v.toStringAsFixed(1),
        ),
        slider(
          'width',
          tr(context, 'Max width', 'Ancho máximo'),
          0.5,
          1,
          1,
          fmt: (v) => '${(v * 100).round()}%',
        ),
        slider('spacing', tr(context, 'Spacing', 'Espaciado'), 0, 20, 4),
        header(tr(context, 'Text', 'Texto')),
        PrismListRow(
          leading: const Icon(Icons.font_download_outlined),
          title: Text(tr(context, 'Font', 'Fuente')),
          subtitle: Text(
            effective.fontFamily == null
                ? tr(context, 'App font', 'Fuente de la app')
                : (PrismFonts.isCatalog(effective.fontFamily)
                      ? PrismFonts.familyOf(effective.fontFamily!)
                      : tr(context, 'Custom font', 'Fuente propia')),
          ),
          showChevron: true,
          onTap: () async {
            final f = await showPrismFontBrowser(
              context,
              current: effective.fontFamily,
              defaultLabel: tr(context, 'App font', 'Fuente de la app'),
            );
            if (f != null) set('font', f.key);
          },
        ),
        slider('fontSize', tr(context, 'Size', 'Tamaño'), 11, 22, 15),
        slider(
          'lineHeight',
          tr(context, 'Line height', 'Interlineado'),
          1,
          1.8,
          1.3,
          fmt: (v) => v.toStringAsFixed(2),
        ),
        slider(
          'letterSpacing',
          tr(context, 'Letter spacing', 'Espaciado de letras'),
          -0.5,
          2,
          0,
          fmt: (v) => v.toStringAsFixed(1),
        ),
        slider(
          'fontWeight',
          tr(context, 'Weight', 'Grosor'),
          300,
          700,
          400,
          divisions: 4,
        ),
        header(tr(context, 'Details', 'Detalles')),
        toggle('showAvatars', tr(context, 'Avatars', 'Avatares'), true),
        if (effective.showAvatars ?? true)
          slider(
            'avatar',
            tr(context, 'Avatar size', 'Tamaño de avatar'),
            20,
            48,
            36,
          ),
        toggle('names', tr(context, 'Names', 'Nombres'), true),
        toggle('timestamps', tr(context, 'Times', 'Horas'), true),
        toggle('anim', tr(context, 'Animations', 'Animaciones'), true),
        if (showBackground) ...[
          header(tr(context, 'Background', 'Fondo')),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (v, en, sp) in const [
                ('none', 'App background', 'Fondo de la app'),
                ('color', 'Colour', 'Color'),
                ('gradient', 'Gradient', 'Degradado'),
                ('pattern', 'Pattern', 'Patrón'),
                ('image', 'Image', 'Imagen'),
              ])
                PrismChip(
                  label: tr(context, en, sp),
                  selected: (effective.bgType ?? 'none') == v,
                  onTap: () => set('bgType', v == 'none' ? null : v),
                ),
            ],
          ),
          if (effective.bgType case 'color' || 'gradient' || 'pattern')
            colorRow('bgColor', tr(context, 'Colour', 'Color')),
          if (effective.bgType == 'gradient')
            colorRow('bgColor2', tr(context, 'Second colour', 'Segundo color')),
          if (effective.bgType == 'pattern')
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (v, en, sp) in chatPatterns)
                    PrismChip(
                      label: tr(context, en, sp),
                      selected: (effective.pattern ?? 'dots') == v,
                      onTap: () => set('pattern', v),
                    ),
                ],
              ),
            ),
          if (effective.bgType == 'image') ...[
            PrismListRow(
              leading: const Icon(Icons.image_outlined),
              title: Text(tr(context, 'Choose image', 'Elegir imagen')),
              subtitle: Text(
                effective.bgImage == null
                    ? tr(context, 'From your media library', 'De tu biblioteca')
                    : tr(context, 'Chosen', 'Elegida'),
              ),
              showChevron: true,
              onTap: () async {
                final p = await showMediaPicker(
                  context,
                  ref,
                  groups: {MediaGroup.images},
                );
                if (p != null && p.isNotEmpty) set('bgImage', p.first);
              },
            ),
            slider('bgBlur', tr(context, 'Blur', 'Desenfoque'), 0, 20, 0),
          ],
          if (effective.bgType != null) ...[
            slider(
              'bgDim',
              tr(context, 'Soften', 'Suavizar'),
              0,
              0.9,
              0,
              fmt: (v) => '${(v * 100).round()}%',
            ),
            slider(
              'bgOpacity',
              tr(context, 'Strength', 'Intensidad'),
              0.1,
              1,
              1,
              fmt: (v) => '${(v * 100).round()}%',
            ),
          ],
        ],
        const SizedBox(height: 12),
        if (look.isNotEmpty || presetId != null)
          PrismButton(
            label: tr(context, 'Reset this level', 'Restablecer este nivel'),
            icon: Icons.restart_alt,
            tone: PrismButtonTone.subtle,
            onPressed: () => onChanged(const {}, null),
          ),
      ],
    );
  }
}

// ── Global appearance screen ─────────────────────────────────────────────────

/// Chat appearance for every conversation, plus optional per-sender looks.
/// Prism Default stays in place until something here is changed.
class ChatAppearanceScreen extends ConsumerStatefulWidget {
  const ChatAppearanceScreen({super.key});
  @override
  ConsumerState<ChatAppearanceScreen> createState() =>
      _ChatAppearanceScreenState();
}

class _ChatAppearanceScreenState extends ConsumerState<ChatAppearanceScreen> {
  String _tab = 'all';

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(chatPlusSettingsProvider);
    final a = ref.read(chatPlusActionsProvider);
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    final members = (ref.watch(allMembersProvider).value ?? const <Member>[])
        .where((m) => !m.isDeleted)
        .toList();
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'Chat appearance', 'Apariencia del chat'),
        showBackButton: true,
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + NavBarInset.of(context)),
        children: [
          PrismSegmentedControl<String>(
            segments: [
              PrismSegment(
                value: 'all',
                label: tr(context, 'All chats', 'Todos los chats'),
              ),
              PrismSegment(
                value: 'senders',
                label: tr(context, 'Per sender', 'Por persona'),
              ),
            ],
            selected: _tab,
            onChanged: (v) => setState(() => _tab = v),
          ),
          const SizedBox(height: 12),
          ...switchIn(_tab, [
            if (_tab == 'all') ...[
              Text(
                tr(
                  context,
                  'Applies to every conversation. A conversation’s own look, set in its Studio, goes on top.',
                  'Se aplica a todas las conversaciones. El aspecto propio de cada conversación, en su Estudio, va encima.',
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              ChatAppearanceEditor(
                look: s.appearance,
                presetId: s.presetId,
                onChanged: (look, preset) async {
                  await a.saveSettings({'look': look, 'preset': preset});
                },
              ),
            ] else ...[
              Text(
                tr(
                  context,
                  'Give a sender their own message style. It applies to the messages they write, in every conversation.',
                  'Da a alguien su propio estilo de mensaje. Se aplica a lo que escribe, en todas las conversaciones.',
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              if (members.isEmpty)
                EmptyState(
                  icon: const Icon(Icons.people_outline),
                  title: tr(context, 'No members yet', 'Aún no hay miembros'),
                  subtitle: tr(
                    context,
                    'Add members to give them their own style.',
                    'Añade miembros para darles su propio estilo.',
                  ),
                ),
              for (final m in members)
                PrismListRow(
                  leading: MemberAvatar(
                    emoji: m.emoji,
                    memberName: m.name,
                    avatarImageData: m.avatarImageData,
                    customColorEnabled: m.customColorEnabled,
                    customColorHex: m.customColorHex,
                    size: 36,
                  ),
                  title: Text(m.effectiveName(preferDisplayName: prefer)),
                  subtitle: Text(
                    s.senderLook(m.id) == null
                        ? tr(
                            context,
                            'Conversation look',
                            'Aspecto de la conversación',
                          )
                        : tr(context, 'Own style', 'Estilo propio'),
                  ),
                  showChevron: true,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => _SenderLookScreen(member: m),
                    ),
                  ),
                ),
            ],
          ]),
        ],
      ),
    );
  }
}

class _SenderLookScreen extends ConsumerWidget {
  const _SenderLookScreen({required this.member});
  final Member member;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(chatPlusSettingsProvider);
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    final global = ref.watch(chatLookProvider(null));
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: member.effectiveName(preferDisplayName: prefer),
        showBackButton: true,
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + NavBarInset.of(context)),
        children: [
          ChatAppearanceEditor(
            look: s.senderLook(member.id) ?? const {},
            presetId: null,
            inherited: global,
            showPresets: false,
            showBackground: false,
            onChanged: (look, _) => ref
                .read(chatPlusActionsProvider)
                .setSenderLook(member.id, look),
          ),
        ],
      ),
    );
  }
}

// ── Conversation screen pieces ───────────────────────────────────────────────

/// The conversation's look background behind the message list.
class ConversationBackdrop extends ConsumerWidget {
  const ConversationBackdrop({
    super.key,
    required this.conversationId,
    required this.child,
  });
  final String conversationId;
  final Widget child;
  @override
  Widget build(BuildContext context, WidgetRef ref) => ChatBackground(
    look: ref.watch(chatLookProvider(conversationId)),
    child: child,
  );
}

/// Shown in an empty conversation: its welcome message, purpose and
/// guidelines from the Studio, or [fallback] when none are set.
class ConversationWelcome extends ConsumerWidget {
  const ConversationWelcome({
    super.key,
    required this.conversationId,
    required this.fallback,
  });
  final String conversationId;
  final Widget fallback;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(convStudioProvider(conversationId));
    if (s.welcome == null && s.purpose == null && s.guidelines == null) {
      return fallback;
    }
    final theme = Theme.of(context);
    final es = Localizations.localeOf(context).languageCode == 'es';
    final accent = s.accent == null
        ? theme.colorScheme.primary
        : Color(s.accent!);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(s.type.icon, size: 44, color: accent),
              const SizedBox(height: 6),
              Text(
                es ? s.type.es : s.type.en,
                style: theme.textTheme.labelLarge?.copyWith(color: accent),
              ),
              if (s.welcome != null) ...[
                const SizedBox(height: 12),
                Text(
                  s.welcome!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
              ],
              if (s.purpose != null) ...[
                const SizedBox(height: 8),
                Text(
                  s.purpose!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (s.guidelines != null) ...[
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: accent.withValues(alpha: 0.25)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr(context, 'Guidelines', 'Normas'),
                        style: theme.textTheme.labelLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(s.guidelines!, style: theme.textTheme.bodyMedium),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
