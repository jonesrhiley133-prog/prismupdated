import 'package:intl/intl.dart';

import 'package:prism_plurality/domain/models/location.dart';
import 'package:prism_plurality/features/calendar/widgets/calendar_colors.dart';
import 'package:prism_plurality/features/locations/hub/location_meta.dart';
import 'package:prism_plurality/features/locations/providers/location_providers.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// A place's accent colour: its own accent, then its colour, then primary.
Color placeAccent(
  BuildContext context,
  SavedLocation? place,
  PlaceMeta? meta,
) =>
    parseHexColor(meta?.accentHex) ??
    parseHexColor(place?.colorHex) ??
    Theme.of(context).colorScheme.primary;

/// Rounded tile with the place's icon or emoji.
class PlaceGlyph extends StatelessWidget {
  const PlaceGlyph({
    super.key,
    required this.place,
    required this.meta,
    this.size = 44,
  });
  final SavedLocation? place;
  final PlaceMeta? meta;
  final double size;

  @override
  Widget build(BuildContext context) {
    final accent = placeAccent(context, place, meta);
    final icon = meta?.icon;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.2),
        borderRadius: prismCorners(context, size * 0.3),
      ),
      child: icon != null && iconChoices.containsKey(icon)
          ? Icon(iconChoices[icon], color: accent, size: size * 0.5)
          : Text(place?.emoji ?? '📍', style: TextStyle(fontSize: size * 0.48)),
    );
  }
}

/// Small label chip for a category.
class CategoryChip extends ConsumerWidget {
  const CategoryChip({super.key, required this.categoryId});
  final String categoryId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(locationSettingsProvider).category(categoryId);
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: theme.colorScheme.onSurface.withValues(alpha: 0.07),
        borderRadius: prismRound(context),
      ),
      child: Text(
        '${c.emoji} ${c.label(context)}',
        style: theme.textTheme.labelSmall,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

/// Last finished visit end per place.
final placeLastVisitProvider = Provider<Map<String, DateTime>>((ref) {
  final out = <String, DateTime>{};
  for (final s in ref.watch(locationSessionsProvider).value ?? const []) {
    final t = s.endedAt ?? DateTime.now();
    final cur = out[s.locationId];
    if (cur == null || t.isAfter(cur)) out[s.locationId] = t;
  }
  return out;
});

/// Visit counts per place.
final placeVisitCountProvider = Provider<Map<String, int>>((ref) {
  final out = <String, int>{};
  for (final s in ref.watch(locationSessionsProvider).value ?? const []) {
    out[s.locationId] = (out[s.locationId] ?? 0) + 1;
  }
  return out;
});

String relativeDay(BuildContext context, DateTime t) {
  final now = DateTime.now();
  final d = DateTime(t.year, t.month, t.day);
  final today = DateTime(now.year, now.month, now.day);
  final diff = today.difference(d).inDays;
  if (diff == 0) return tr(context, 'Today', 'Hoy');
  if (diff == 1) return tr(context, 'Yesterday', 'Ayer');
  if (diff < 7) {
    return DateFormat.EEEE(
      Localizations.localeOf(context).toString(),
    ).format(t);
  }
  return DateFormat.MMMd(Localizations.localeOf(context).toString()).format(t);
}

/// A saved place in one of the four layouts.
class PlaceCard extends ConsumerWidget {
  const PlaceCard({
    super.key,
    required this.place,
    this.layout = 'list',
    this.isActive = false,
    this.onTap,
    this.onLongPress,
  });
  final SavedLocation place;
  final String layout;
  final bool isActive;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final meta = ref.watch(placeMetaProvider(place.id));
    final last = ref.watch(placeLastVisitProvider)[place.id];
    final count = ref.watch(placeVisitCountProvider)[place.id] ?? 0;
    final accent = placeAccent(context, place, meta);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final status = isActive
        ? tr(context, 'You’re here now', 'Estás aquí ahora')
        : last == null
        ? tr(context, 'No visits yet', 'Sin visitas aún')
        : tr(
            context,
            'Last visit ${relativeDay(context, last).toLowerCase()} · $count visits',
            'Última visita ${relativeDay(context, last).toLowerCase()} · $count visitas',
          );
    final address = meta.hideAddress ? null : place.address;

    Widget badges() => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (meta.isTracked)
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Tooltip(
              message: tr(context, 'Auto-detect on', 'Detección automática'),
              child: Icon(
                PhosphorIcons.broadcast(),
                size: 16,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        if (place.isFavorite)
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Icon(
              PhosphorIcons.star(PhosphorIconsStyle.fill),
              size: 16,
              color: accent,
            ),
          ),
      ],
    );

    if (layout == 'compact') {
      return PrismSurface(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        onTap: onTap,
        onLongPress: onLongPress,
        accentColor: isActive ? accent : null,
        child: Row(
          children: [
            PlaceGlyph(place: place, meta: meta, size: 30),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                place.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyLarge,
              ),
            ),
            if (isActive)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Icon(
                  PhosphorIcons.mapPin(PhosphorIconsStyle.fill),
                  size: 16,
                  color: accent,
                ),
              ),
            badges(),
          ],
        ),
      );
    }

    if (layout == 'banner') {
      final banner =
          meta.banner ?? (meta.photos.isNotEmpty ? meta.photos.first : null);
      return PrismSurface(
        margin: const EdgeInsets.only(bottom: 12),
        padding: EdgeInsets.zero,
        onTap: onTap,
        onLongPress: onLongPress,
        accentColor: isActive ? accent : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(PrismTokens.radiusMedium),
              ),
              child: SizedBox(
                height: 110,
                child: banner != null
                    ? PrismMediaView(id: banner)
                    : ColoredBox(
                        color: accent.withValues(alpha: 0.18),
                        child: Center(
                          child: PlaceGlyph(place: place, meta: meta, size: 52),
                        ),
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${place.emoji ?? ''} ${place.name}'.trim(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(status, style: muted),
                      ],
                    ),
                  ),
                  CategoryChip(categoryId: meta.categoryId),
                  badges(),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // list
    return PrismSurface(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      onLongPress: onLongPress,
      accentColor: isActive ? accent : null,
      child: Row(
        children: [
          PlaceGlyph(place: place, meta: meta),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        place.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    badges(),
                  ],
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    CategoryChip(categoryId: meta.categoryId),
                    if (meta.photos.isNotEmpty)
                      Text('🖼 ${meta.photos.length}', style: muted),
                  ],
                ),
                if (address != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    address,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: muted,
                  ),
                ],
                const SizedBox(height: 2),
                Text(status, style: muted),
              ],
            ),
          ),
          if (meta.photos.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: ClipRRect(
                borderRadius: prismCorners(context, 10),
                child: PrismMediaView(
                  id: meta.photos.first,
                  width: 52,
                  height: 52,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Section heading with an optional trailing action.
class LocSectionHeader extends StatelessWidget {
  const LocSectionHeader(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 0, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (action != null)
            PrismButton(
              label: action!,
              density: PrismControlDensity.compact,
              onPressed: onAction ?? () {},
            ),
        ],
      ),
    );
  }
}
