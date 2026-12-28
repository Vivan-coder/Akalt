import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../utils/bahrain.dart';

/// OpenStreetMap, with the attribution its licence requires.
class AkaltMap extends StatelessWidget {
  final List<Marker> markers;
  final LatLng center;
  final double zoom;
  final void Function(LatLng point)? onTap;
  final void Function(LatLng point)? onLongPress;

  const AkaltMap({
    super.key,
    required this.markers,
    this.center = bahrainCenter,
    this.zoom = 11,
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return FlutterMap(
      options: MapOptions(
        initialCenter: center,
        initialZoom: zoom,
        onTap: (_, point) => onTap?.call(point),
        onLongPress: (_, point) => onLongPress?.call(point),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.akalt.dev',
        ),
        MarkerLayer(markers: markers),
        const SimpleAttributionWidget(
          source: Text(
            'OpenStreetMap contributors',
            style: TextStyle(color: Colors.black),
          ),
          backgroundColor: Colors.white70,
        ),
      ],
    );
  }
}
