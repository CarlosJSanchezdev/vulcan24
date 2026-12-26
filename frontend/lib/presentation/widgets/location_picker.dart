import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import '../../data/models/technician_model.dart';
import '../themes/app_theme.dart';

class LocationPicker extends StatefulWidget {
  final double? initialLatitude;
  final double? initialLongitude;
  final List<Technician> technicians;
  final Function(double lat, double lng) onLocationSelected;
  final bool showTechnicians;

  const LocationPicker({
    super.key,
    this.initialLatitude,
    this.initialLongitude,
    this.technicians = const [],
    required this.onLocationSelected,
    this.showTechnicians = false,
  });

  @override
  State<LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends State<LocationPicker> {
  final MapController _mapController = MapController();
  LatLng? _selectedLocation;
  List<Marker> _markers = [];
  bool _isLoading = true;

  static const LatLng _defaultCenter = LatLng(4.7110, -74.0721);

  @override
  void initState() {
    super.initState();
    _selectedLocation = widget.initialLatitude != null && widget.initialLongitude != null
        ? LatLng(widget.initialLatitude!, widget.initialLongitude!)
        : null;
    _updateMarkers();
    _isLoading = false;
  }

  @override
  void didUpdateWidget(LocationPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.technicians != oldWidget.technicians) {
      _updateMarkers();
    }
  }

  void _updateMarkers() {
    final markers = <Marker>[];

    if (_selectedLocation != null) {
      markers.add(Marker(
        point: _selectedLocation!,
        width: 40,
        height: 40,
        child: const Icon(
          Icons.location_on,
          color: AppColors.primary,
          size: 40,
        ),
      ));
    }

    if (widget.showTechnicians) {
      for (final tech in widget.technicians) {
        if (tech.latitude != null && tech.longitude != null) {
          markers.add(Marker(
            point: LatLng(tech.latitude!, tech.longitude!),
            width: 40,
            height: 40,
            child: Tooltip(
              message: tech.user?.name ?? 'Técnico',
              child: const Icon(
                Icons.location_on,
                color: AppColors.success,
                size: 40,
              ),
            ),
          ));
        }
      }
    }

    _markers = markers;
  }

  Future<void> _getCurrentLocation() async {
    setState(() => _isLoading = true);
    try {
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        await Geolocator.requestPermission();
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      _selectedLocation = LatLng(position.latitude, position.longitude);
      _updateMarkers();

      _mapController.move(_selectedLocation!, 15);
    } catch (e) {
      _selectedLocation = _defaultCenter;
      _updateMarkers();
    }
    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    final initialPosition = _selectedLocation ?? _defaultCenter;

    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              FlutterMap(
                options: MapOptions(
                  initialCenter: initialPosition,
                  initialZoom: 14,
                  onTap: (tapPosition, latLng) {
                    setState(() {
                      _selectedLocation = latLng;
                      _updateMarkers();
                    });
                    widget.onLocationSelected(latLng.latitude, latLng.longitude);
                  },
                ),
                mapController: _mapController,
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.roadassist.app',
                  ),
                  MarkerLayer(markers: _markers),
                ],
              ),
              if (_isLoading)
                const Center(
                  child: CircularProgressIndicator(),
                ),
              Positioned(
                bottom: 16,
                right: 16,
                child: Column(
                  children: [
                    FloatingActionButton.small(
                      heroTag: 'location',
                      onPressed: _getCurrentLocation,
                      child: const Icon(Icons.my_location),
                    ),
                    if (_selectedLocation != null) ...[
                      const SizedBox(height: 8),
                      FloatingActionButton.small(
                        heroTag: 'center',
                        onPressed: () {
                          _mapController.move(_selectedLocation!, 15);
                        },
                        child: const Icon(Icons.center_focus_strong),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.all(12),
          color: Theme.of(context).cardColor,
          child: Row(
            children: [
              Icon(
                Icons.location_on,
                color: _selectedLocation != null ? AppColors.success : AppColors.textSecondary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _selectedLocation != null
                      ? 'Lat: ${_selectedLocation!.latitude.toStringAsFixed(6)}\nLng: ${_selectedLocation!.longitude.toStringAsFixed(6)}'
                      : 'Toca el mapa para seleccionar ubicación',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
