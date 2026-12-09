import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/servilink_theme.dart';
import '../models/catalog.dart';

class ServiceMap extends StatefulWidget {
  const ServiceMap({
    this.services = const [],
    this.selected,
    this.onSelect,
    this.onService,
    this.focused,
    this.focusRevision = 0,
    super.key,
  });
  final List<Service> services;
  final LatLng? selected;
  final ValueChanged<LatLng>? onSelect;
  final ValueChanged<Service>? onService;
  final Service? focused;
  final int focusRevision;

  @override
  State<ServiceMap> createState() => _ServiceMapState();
}

class _ServiceMapState extends State<ServiceMap> {
  final controller = MapController();
  LatLng? current;
  bool locating = false;
  bool tilesFailed = false;
  int tileAttempt = 0;

  @override
  void didUpdateWidget(covariant ServiceMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final service = widget.focused;
    if (service != null &&
        (oldWidget.focused?.id != service.id ||
            oldWidget.focusRevision != widget.focusRevision)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.focused?.id == service.id) {
          controller.move(service.location, 16);
        }
      });
    }
  }

  void showTileError() {
    if (tilesFailed) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !tilesFailed) setState(() => tilesFailed = true);
    });
  }

  void zoom(double delta) {
    final camera = controller.camera;
    controller.move(camera.center, (camera.zoom + delta).clamp(3.0, 19.0));
  }

  Future<void> locate() async {
    setState(() => locating = true);
    try {
      if (!kIsWeb) {
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          throw StateError('Permiso de ubicación denegado');
        }
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (!mounted) return;
      final point = LatLng(position.latitude, position.longitude);
      setState(() => current = point);
      controller.move(point, 15);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Activa la ubicación y revisa los permisos del dispositivo.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      FlutterMap(
        mapController: controller,
        options: MapOptions(
          initialCenter:
              widget.selected ??
              (widget.services.isEmpty
                  ? const LatLng(-17.3935, -66.1570)
                  : widget.services.first.location),
          initialZoom: 12,
          minZoom: 3,
          maxZoom: 19,
          backgroundColor: ink,
          onTap: (_, point) => widget.onSelect?.call(point),
        ),
        children: [
          TileLayer(
            key: ValueKey(tileAttempt),
            urlTemplate: const String.fromEnvironment(
              'OSM_TILE_URL',
              defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            ),
            userAgentPackageName: 'ServiLink',
            panBuffer: 0,
            errorTileCallback: (_, _, _) => showTileError(),
          ),
          MarkerLayer(
            markers: [
              for (final service in widget.services)
                Marker(
                  point: service.location,
                  width: 48,
                  height: 48,
                  child: IconButton(
                    tooltip: service.title,
                    onPressed: () => widget.onService?.call(service),
                    icon: Icon(
                      Icons.location_on,
                      color: widget.focused?.id == service.id
                          ? const Color(0xffbe264c)
                          : const Color(0xff5a39a4),
                      size: 36,
                    ),
                  ),
                ),
              if (widget.selected case final point?)
                Marker(
                  point: point,
                  child: const Icon(
                    Icons.location_on,
                    color: terracotta,
                    size: 38,
                  ),
                ),
              if (current case final point?)
                Marker(
                  point: point,
                  child: const Icon(Icons.my_location, color: Colors.blue),
                ),
            ],
          ),
          SimpleAttributionWidget(
            source: const Text('OpenStreetMap contributors'),
            onTap: () =>
                launchUrl(Uri.https('www.openstreetmap.org', '/copyright')),
          ),
        ],
      ),
      Positioned(
        top: 12,
        right: 12,
        child: Card(
          color: Theme.of(context).colorScheme.surface,
          child: Column(
            children: [
              IconButton(
                tooltip: 'Mi ubicación',
                onPressed: locating ? null : locate,
                icon: locating
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location),
              ),
              IconButton(
                tooltip: 'Acercar',
                onPressed: () => zoom(1),
                icon: const Icon(Icons.add),
              ),
              IconButton(
                tooltip: 'Alejar',
                onPressed: () => zoom(-1),
                icon: const Icon(Icons.remove),
              ),
            ],
          ),
        ),
      ),
      if (tilesFailed)
        Positioned(
          top: 12,
          left: 12,
          right: 80,
          child: Card(
            color: Theme.of(context).colorScheme.surface,
            child: ListTile(
              dense: true,
              title: const Text('Algunas zonas del mapa no cargaron.'),
              trailing: IconButton(
                tooltip: 'Reintentar el mapa',
                icon: const Icon(Icons.refresh),
                onPressed: () => setState(() {
                  tilesFailed = false;
                  tileAttempt++;
                }),
              ),
            ),
          ),
        ),
    ],
  );
}
