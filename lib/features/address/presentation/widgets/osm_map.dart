import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/address.dart';

LatLng _ll(GeoPoint p) => LatLng(p.latitude, p.longitude);

/// OpenStreetMap through flutter_map: free and without an API key.
///
/// - Display mode: the address pin, the store and a dashed line between them.
/// - Picker mode ([onMove] set): the pin stays in the middle and the buyer
///   drags the map under it, like ride-hailing apps.
class OsmMap extends StatefulWidget {
  const OsmMap({super.key, required this.point, this.onMove, this.showStore = true, this.height = 220});

  final GeoPoint point;
  final ValueChanged<GeoPoint>? onMove;
  final bool showStore;
  final double height;

  bool get picker => onMove != null;

  @override
  State<OsmMap> createState() => _OsmMapState();
}

class _OsmMapState extends State<OsmMap> {
  final _controller = MapController();
  bool _ready = false;

  @override
  void didUpdateWidget(OsmMap old) {
    super.didUpdateWidget(old);
    // The point changed from outside (search result): move the camera. A
    // change that came from dragging the map is already at the center.
    if (_ready && widget.point != old.point) {
      final center = _controller.camera.center;
      final target = _ll(widget.point);
      if (const Distance().as(LengthUnit.Meter, center, target) > 5) {
        _controller.move(target, _controller.camera.zoom < 15 ? 16 : _controller.camera.zoom);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final point = _ll(widget.point);
    final store = _ll(storeLocation);
    final fitBoth = !widget.picker && widget.showStore;

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppSizes.radius12),
      child: SizedBox(
        height: widget.height,
        child: Stack(
          children: [
            FlutterMap(
              mapController: _controller,
              options: MapOptions(
                initialCenter: point,
                initialZoom: 16,
                initialCameraFit: fitBoth
                    ? CameraFit.bounds(bounds: LatLngBounds(point, store), padding: const EdgeInsets.all(40))
                    : null,
                interactionOptions: InteractionOptions(
                  flags: widget.picker ? InteractiveFlag.all & ~InteractiveFlag.rotate : InteractiveFlag.none,
                ),
                onMapReady: () => _ready = true,
                onPositionChanged: widget.picker
                    ? (camera, hasGesture) {
                        if (hasGesture) widget.onMove!(GeoPoint(camera.center.latitude, camera.center.longitude));
                      }
                    : null,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.aulansah.rombong',
                ),
                if (fitBoth)
                  PolylineLayer(polylines: [
                    Polyline(
                      points: [store, point],
                      color: AppColors.primary,
                      strokeWidth: 3,
                      pattern: StrokePattern.dashed(segments: const [8, 8]),
                    ),
                  ]),
                MarkerLayer(markers: [
                  if (widget.showStore)
                    Marker(point: store, width: 28, height: 28, child: const _StoreMarker()),
                  if (!widget.picker)
                    Marker(point: point, width: 36, height: 44, alignment: Alignment.topCenter, child: const _Pin()),
                ]),
                RichAttributionWidget(
                  alignment: AttributionAlignment.bottomRight,
                  attributions: [
                    TextSourceAttribution(
                      'OpenStreetMap contributors',
                      onTap: () => launchUrl(Uri.parse('https://www.openstreetmap.org/copyright')),
                    ),
                  ],
                ),
              ],
            ),
            // Picker: the pin is drawn over the map, its tip on the center.
            if (widget.picker)
              const IgnorePointer(
                child: Center(
                  child: Padding(padding: EdgeInsets.only(bottom: 44), child: _Pin()),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Pin extends StatelessWidget {
  const _Pin();

  @override
  Widget build(BuildContext context) {
    return const Icon(Icons.location_on, size: 44, color: AppColors.primary, shadows: [
      Shadow(color: Color(0x40000000), blurRadius: 6, offset: Offset(0, 2)),
    ]);
  }
}

class _StoreMarker extends StatelessWidget {
  const _StoreMarker();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.text,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white, width: 2),
      ),
      alignment: Alignment.center,
      child: const Text('R', style: TextStyle(color: AppColors.accent, fontWeight: FontWeight.w800, fontSize: 12)),
    );
  }
}
