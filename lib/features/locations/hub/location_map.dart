import 'package:collection/collection.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:prism_plurality/domain/models/location.dart';
import 'package:prism_plurality/features/locations/hub/location_meta.dart';
import 'package:prism_plurality/features/locations/hub/location_tracking.dart';
import 'package:prism_plurality/features/locations/hub/location_widgets.dart';
import 'package:prism_plurality/features/locations/providers/location_providers.dart';
import 'package:prism_plurality/features/locations/views/location_editor_sheet.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_spinner.dart';

/// The phone's last fix, only while this screen asked for it.
class MyPosition {
  const MyPosition(this.point, this.accuracy, this.at);
  final LatLng point;
  final double accuracy;
  final DateTime at;
}

class MyPositionNotifier extends Notifier<MyPosition?> {
  @override
  MyPosition? build() => null;

  Future<MyPosition?> locate() async {
    final p = await currentPosition();
    if (p == null) return null;
    final v = MyPosition(
      LatLng(p.latitude, p.longitude),
      p.accuracy,
      DateTime.now(),
    );
    state = v;
    return v;
  }

  void clear() => state = null;
}

final myPositionProvider = NotifierProvider<MyPositionNotifier, MyPosition?>(
  MyPositionNotifier.new,
);

/// Saved places (with their detection radius) and, when you ask, your own
/// position. Map tiles are opt-in because loading them tells a tile server
/// which area you're looking at.
class LocationMapView extends ConsumerStatefulWidget {
  const LocationMapView({
    super.key,
    required this.onOpenPlace,
    this.height,
    this.interactive = true,
    this.focusPlaceId,
  });

  final ValueChanged<String> onOpenPlace;
  final double? height;
  final bool interactive;
  final String? focusPlaceId;

  @override
  ConsumerState<LocationMapView> createState() => _LocationMapViewState();
}

class _LocationMapViewState extends ConsumerState<LocationMapView> {
  final _map = MapController();
  bool _locating = false;

  Future<void> _locate() async {
    setState(() => _locating = true);
    final p = await ref.read(myPositionProvider.notifier).locate();
    if (!mounted) return;
    setState(() => _locating = false);
    if (p == null) {
      PrismToast.show(
        context,
        message: tr(
          context,
          'Location isn’t available. Check it’s switched on and allowed for Prism.',
          'La ubicación no está disponible. Revisa que esté activada y permitida.',
        ),
      );
      return;
    }
    _map.move(p.point, 16);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final places =
        ref.watch(savedLocationsProvider).value ?? const <SavedLocation>[];
    final metas = ref.watch(placeMetaMapProvider);
    final tiles = ref.watch(locationPrefsProvider).mapTiles;
    final me = ref.watch(myPositionProvider);
    final active = ref.watch(activeLocationSessionProvider);
    final mapped = [
      for (final p in places)
        if (metas[p.id]?.hasCoords ?? false) (p, metas[p.id]!),
    ];
    final points = [
      for (final (_, m) in mapped) LatLng(m.lat!, m.lng!),
      if (me != null) me.point,
    ];
    final focus = mapped.firstWhereOrNull(
      (e) => e.$1.id == widget.focusPlaceId,
    );
    final dark = theme.brightness == Brightness.dark;

    final map = FlutterMap(
      mapController: _map,
      options: MapOptions(
        initialCenter: focus != null
            ? LatLng(focus.$2.lat!, focus.$2.lng!)
            : points.isNotEmpty
            ? points.first
            : const LatLng(20, 0),
        initialZoom: focus != null ? 16 : (points.isEmpty ? 2 : 14),
        initialCameraFit: focus == null && points.length > 1
            ? CameraFit.coordinates(
                coordinates: points,
                padding: const EdgeInsets.all(48),
                maxZoom: 17,
              )
            : null,
        backgroundColor: dark
            ? const Color(0xFF14203A)
            : const Color(0xFFE6EBF3),
        interactionOptions: InteractionOptions(
          flags: widget.interactive
              ? InteractiveFlag.all & ~InteractiveFlag.rotate
              : InteractiveFlag.none,
        ),
        onTap: widget.interactive ? null : (_, _) => widget.onOpenPlace(''),
        onLongPress: widget.interactive
            ? (_, point) => showLocationEditor(
                context,
                lat: point.latitude,
                lng: point.longitude,
              )
            : null,
      ),
      children: [
        if (tiles)
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.prismplural.prism',
            maxZoom: 19,
          )
        else
          const _GridLayer(),
        CircleLayer(
          circles: [
            for (final (p, m) in mapped)
              CircleMarker(
                point: LatLng(m.lat!, m.lng!),
                radius: m.radius,
                useRadiusInMeter: true,
                color: placeAccent(context, p, m).withValues(alpha: 0.16),
                borderColor: placeAccent(context, p, m).withValues(alpha: 0.7),
                borderStrokeWidth: 1.5,
              ),
            if (me != null)
              CircleMarker(
                point: me.point,
                radius: me.accuracy.clamp(5, 500),
                useRadiusInMeter: true,
                color: theme.colorScheme.primary.withValues(alpha: 0.12),
                borderColor: Colors.transparent,
              ),
          ],
        ),
        MarkerLayer(
          markers: [
            for (final (p, m) in mapped)
              Marker(
                point: LatLng(m.lat!, m.lng!),
                width: 44,
                height: 44,
                child: GestureDetector(
                  onTap: () => widget.onOpenPlace(p.id),
                  child: Tooltip(
                    message: p.name,
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: theme.colorScheme.surface,
                        border: Border.all(
                          color: placeAccent(context, p, m),
                          width: active?.locationId == p.id ? 3 : 2,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        p.emoji ?? '📍',
                        style: const TextStyle(fontSize: 20),
                      ),
                    ),
                  ),
                ),
              ),
            if (me != null)
              Marker(
                point: me.point,
                width: 20,
                height: 20,
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: theme.colorScheme.primary,
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                ),
              ),
          ],
        ),
        if (tiles)
          const SimpleAttributionWidget(
            source: Text('OpenStreetMap contributors'),
          ),
      ],
    );

    final framed = ClipRRect(
      borderRadius: BorderRadius.circular(PrismTokens.radiusMedium),
      child: SizedBox(
        height: widget.height,
        child: Stack(
          children: [
            Positioned.fill(child: map),
            if (widget.interactive)
              Positioned(
                right: 10,
                bottom: 10,
                child: Column(
                  children: [
                    if (currentPositionSupported)
                      _MapButton(
                        icon: PhosphorIcons.navigationArrow(),
                        tooltip: tr(context, 'Show me', 'Mostrarme'),
                        busy: _locating,
                        onTap: _locate,
                      ),
                    const SizedBox(height: 8),
                    _MapButton(
                      icon: PhosphorIcons.cornersOut(),
                      tooltip: tr(context, 'Fit all places', 'Ver todos'),
                      onTap: () {
                        if (points.length > 1) {
                          _map.fitCamera(
                            CameraFit.coordinates(
                              coordinates: points,
                              padding: const EdgeInsets.all(48),
                              maxZoom: 17,
                            ),
                          );
                        } else if (points.length == 1) {
                          _map.move(points.first, 16);
                        }
                      },
                    ),
                  ],
                ),
              ),
            if (me != null && widget.interactive)
              Positioned(
                left: 10,
                bottom: 10,
                child: _AccuracyBadge(accuracy: me.accuracy),
              ),
          ],
        ),
      ),
    );
    return framed;
  }
}

class _GridLayer extends StatelessWidget {
  const _GridLayer();
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.06);
    return IgnorePointer(
      child: CustomPaint(painter: _GridPainter(c), size: Size.infinite),
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 32) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (double y = 0; y < size.height; y += 32) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) => old.color != color;
}

class _MapButton extends StatelessWidget {
  const _MapButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.busy = false,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool busy;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      shape: const CircleBorder(),
      elevation: 2,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: busy ? null : onTap,
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            width: 42,
            height: 42,
            child: Center(
              child: busy
                  ? PrismSpinner(color: theme.colorScheme.primary, size: 18)
                  : Icon(icon, size: 20),
            ),
          ),
        ),
      ),
    );
  }
}

/// GPS accuracy indicator: good (≤ 25 m), fair (≤ 100 m) or rough.
class _AccuracyBadge extends StatelessWidget {
  const _AccuracyBadge({required this.accuracy});
  final double accuracy;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (label, color) = accuracy <= 25
        ? (tr(context, 'Good', 'Buena'), const Color(0xFF3BA55C))
        : accuracy <= 100
        ? (tr(context, 'Fair', 'Regular'), const Color(0xFFE0A030))
        : (tr(context, 'Rough', 'Baja'), const Color(0xFFD9534F));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: prismRound(context),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            '$label · ±${accuracy.round()} m',
            style: theme.textTheme.labelSmall,
          ),
        ],
      ),
    );
  }
}

/// The Map tab: the map, a tiles opt-in and places without a position.
class LocationMapTab extends ConsumerWidget {
  const LocationMapTab({super.key, required this.onOpenPlace});
  final ValueChanged<String> onOpenPlace;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final tp = ref.watch(locationPrefsProvider);
    final places = ref.watch(sortedSavedLocationsProvider);
    final metas = ref.watch(placeMetaMapProvider);
    final unmapped = places
        .where((p) => !(metas[p.id]?.hasCoords ?? false))
        .toList();
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + NavBarInset.of(context)),
      children: [
        LocationMapView(height: 420, onOpenPlace: onOpenPlace),
        const SizedBox(height: 8),
        Text(
          tr(
            context,
            'Long-press the map to save a place there. Tap a pin to open it.',
            'Mantén pulsado el mapa para guardar un lugar. Toca un pin para abrirlo.',
          ),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 10),
        PrismSurface(
          padding: EdgeInsets.zero,
          child: PrismSwitchRow(
            title: tr(context, 'Show street map', 'Mostrar mapa de calles'),
            subtitle: tr(
              context,
              'Loads map pictures from OpenStreetMap. Their servers see which area you view; your places are never sent.',
              'Carga imágenes de OpenStreetMap. Sus servidores ven la zona que miras; tus lugares nunca se envían.',
            ),
            icon: PhosphorIcons.mapTrifold(),
            value: tp.mapTiles,
            onChanged: (v) => ref.read(locationPrefsProvider.notifier).update({
              'mapTiles': v,
            }),
          ),
        ),
        if (unmapped.isNotEmpty) ...[
          LocSectionHeader(
            tr(context, 'Not on the map yet', 'Aún sin posición'),
          ),
          for (final p in unmapped)
            PlaceCard(
              place: p,
              layout: 'compact',
              onTap: () => onOpenPlace(p.id),
            ),
        ],
      ],
    );
  }
}
