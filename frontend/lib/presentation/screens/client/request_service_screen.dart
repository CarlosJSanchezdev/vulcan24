import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:geolocator/geolocator.dart';
import '../../providers/service_provider.dart';
import '../../widgets/location_picker.dart';
import '../../../core/network/api_exception.dart';

class RequestServiceScreen extends ConsumerStatefulWidget {
  const RequestServiceScreen({super.key});

  @override
  ConsumerState<RequestServiceScreen> createState() => _RequestServiceScreenState();
}

class _RequestServiceScreenState extends ConsumerState<RequestServiceScreen> {
  int? _selectedVehicleId;
  int? _selectedServiceId;
  final _notesController = TextEditingController();
  double? _latitude;
  double? _longitude;
  bool _showMap = false;
  bool _isLoadingLocation = false;

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _getCurrentLocation() async {
    setState(() => _isLoadingLocation = true);
    try {
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        await Geolocator.requestPermission();
      }
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
      });
    } catch (e) {
      setState(() {
        _latitude = 4.7110;
        _longitude = -74.0721;
      });
    }
    setState(() => _isLoadingLocation = false);
  }

  void _onLocationSelected(double lat, double lng) {
    setState(() {
      _latitude = lat;
      _longitude = lng;
    });
  }

  Future<void> _submitRequest() async {
    if (_selectedVehicleId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Seleccione un vehículo para el servicio'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    if (_selectedServiceId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Seleccione el tipo de servicio que necesita'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    if (_latitude == null || _longitude == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Seleccione una ubicación en el mapa o use "Actualizar"'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    try {
      final request = await ref.read(serviceRequestsProvider.notifier).createRequest(
        vehicleId: _selectedVehicleId!,
        serviceId: _selectedServiceId!,
        latitude: _latitude!,
        longitude: _longitude!,
        notes: _notesController.text.isNotEmpty ? _notesController.text : null,
      );

      if (request != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Solicitud creada exitosamente'),
            backgroundColor: Colors.green,
          ),
        );
        context.go('/request/${request.id}');
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo crear la solicitud. Intente nuevamente.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final msg = e is ApiException ? e.message : 'Error de conexión. Verifique su internet.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final vehiclesAsync = ref.watch(vehiclesProvider);
    final servicesAsync = ref.watch(servicesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Solicitar Servicio'),
        actions: [
          TextButton.icon(
            onPressed: () => setState(() => _showMap = !_showMap),
            icon: Icon(_showMap ? Icons.list : Icons.map),
            label: Text(_showMap ? 'Lista' : 'Mapa'),
          ),
        ],
      ),
      body: _showMap
          ? LocationPicker(
              initialLatitude: _latitude,
              initialLongitude: _longitude,
              onLocationSelected: _onLocationSelected,
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Icon(
                            _isLoadingLocation
                                ? Icons.location_searching
                                : _latitude != null
                                    ? Icons.location_on
                                    : Icons.location_off,
                            color: _latitude != null ? Colors.green : Colors.grey,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _isLoadingLocation
                                ? const Text('Obteniendo ubicación...')
                                : Text(
                                    _latitude != null
                                        ? 'Lat: ${_latitude!.toStringAsFixed(4)}, Lng: ${_longitude!.toStringAsFixed(4)}'
                                        : 'Sin ubicación',
                                  ),
                          ),
                          TextButton(
                            onPressed: _getCurrentLocation,
                            child: const Text('Actualizar'),
                          ),
                          const SizedBox(width: 8),
                          TextButton.icon(
                            onPressed: () => setState(() => _showMap = true),
                            icon: const Icon(Icons.map),
                            label: const Text('Ver mapa'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Seleccione su vehículo',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  vehiclesAsync.when(
                    data: (vehicles) {
                      if (vehicles.isEmpty) {
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                const Text('No tiene vehículos registrados'),
                                const SizedBox(height: 8),
                                TextButton(
                                  onPressed: () => context.push('/vehicles'),
                                  child: const Text('Agregar vehículo'),
                                ),
                              ],
                            ),
                          ),
                        );
                      }
                      return Column(
                        children: vehicles.map((vehicle) {
                          return RadioListTile<int>(
                            title: Text(vehicle.displayName),
                            subtitle: Text('Placa: ${vehicle.plate}'),
                            value: vehicle.id,
                            groupValue: _selectedVehicleId,
                            onChanged: (value) {
                              setState(() => _selectedVehicleId = value);
                            },
                          );
                        }).toList(),
                      );
                    },
                    loading: () => const Center(child: CircularProgressIndicator()),
                    error: (e, s) => Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          const Icon(Icons.cloud_off_rounded, size: 48, color: Colors.grey),
                          const SizedBox(height: 8),
                          Text(
                            'Error al cargar vehículos',
                            style: TextStyle(color: Colors.grey[600]),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Seleccione el servicio',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  servicesAsync.when(
                    data: (services) {
                      return Column(
                        children: services.map((service) {
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: RadioListTile<int>(
                              title: Text(service.name),
                              subtitle: Text(
                                '\$${service.basePrice.toStringAsFixed(0)} - ${service.durationMinutes} min',
                              ),
                              value: service.id,
                              groupValue: _selectedServiceId,
                              onChanged: (value) {
                                setState(() => _selectedServiceId = value);
                              },
                            ),
                          );
                        }).toList(),
                      );
                    },
                    loading: () => const Center(child: CircularProgressIndicator()),
                    error: (e, s) => Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          const Icon(Icons.cloud_off_rounded, size: 48, color: Colors.grey),
                          const SizedBox(height: 8),
                          Text(
                            'Error al cargar servicios',
                            style: TextStyle(color: Colors.grey[600]),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Observaciones (opcional)',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _notesController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      hintText: 'Describa el problema o necesidad...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _submitRequest,
                      child: const Text(
                        'Solicitar Servicio',
                        style: TextStyle(fontSize: 16),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
