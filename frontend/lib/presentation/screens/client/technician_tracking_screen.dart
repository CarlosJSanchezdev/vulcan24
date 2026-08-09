import 'dart:async';
import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:intl/intl.dart';
import '../../providers/service_provider.dart';
import '../../../data/models/service_request_model.dart';

class TechnicianTrackingScreen extends ConsumerStatefulWidget {
  final int requestId;

  const TechnicianTrackingScreen({super.key, required this.requestId});

  @override
  ConsumerState<TechnicianTrackingScreen> createState() => _TechnicianTrackingScreenState();
}

class _TechnicianTrackingScreenState extends ConsumerState<TechnicianTrackingScreen> {
  final MapController _mapController = MapController();
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _refreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      ref.read(serviceRequestsProvider.notifier).refreshRequest(widget.requestId);
      _checkStopTimer();
    });
  }

  void _checkStopTimer() {
    final request = ref.read(serviceRequestsProvider).valueOrNull
        ?.firstWhereOrNull((r) => r.id == widget.requestId);
    if (request != null && (request.status == 'finished' || request.status == 'cancelled')) {
      _refreshTimer?.cancel();
      _refreshTimer = null;
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  List<Marker> _buildMarkers(ServiceRequest request) {
    final markers = <Marker>[];

    markers.add(Marker(
      point: LatLng(request.latitude, request.longitude),
      width: 40,
      height: 40,
      child: Tooltip(
        message: 'Tu ubicación',
        child: const Icon(
          Icons.location_on,
          color: Colors.blue,
          size: 40,
        ),
      ),
    ));

    if (request.technician != null &&
        request.technician!.latitude != null &&
        request.technician!.longitude != null) {
      markers.add(Marker(
        point: LatLng(
          request.technician!.latitude!,
          request.technician!.longitude!,
        ),
        width: 40,
        height: 40,
        child: Tooltip(
          message: request.technician!.user?.name ?? 'Técnico',
          child: const Icon(
            Icons.location_on,
            color: Colors.green,
            size: 40,
          ),
        ),
      ));
    }

    return markers;
  }

  @override
  Widget build(BuildContext context) {
    final requestAsync = ref.watch(serviceRequestsProvider.select((state) {
      return state.whenData((list) {
        for (final r in list) {
          if (r.id == widget.requestId) return r;
        }
        return null;
      });
    }));

    return Scaffold(
      appBar: AppBar(
        title: Text('Seguimiento #${widget.requestId}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () =>
                ref.read(serviceRequestsProvider.notifier).refreshRequest(widget.requestId),
          ),
        ],
      ),
      body: requestAsync.when(
        data: (request) {
          if (request == null) {
            return const Center(child: Text('Solicitud no encontrada'));
          }
          return _buildContent(request);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, s) => Center(child: Text('Error: $e')),
      ),
    );
  }

  Widget _buildContent(ServiceRequest request) {
    final currencyFormat = NumberFormat.currency(symbol: '\$');

    return Column(
      children: [
        Expanded(
          flex: 2,
          child: FlutterMap(
            options: MapOptions(
              initialCenter: LatLng(request.latitude, request.longitude),
              initialZoom: 14,
            ),
            mapController: _mapController,
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.roadassist.app',
              ),
              MarkerLayer(markers: _buildMarkers(request)),
            ],
          ),
        ),
        Expanded(
          flex: 3,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              request.service?.name ?? 'Servicio',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            _buildStatusChip(request.status),
                          ],
                        ),
                        const Divider(height: 24),
                        _buildTimeline(request),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (request.technician != null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Técnico asignado',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 24,
                                backgroundColor: Theme.of(context).colorScheme.primary,
                                child: Text(
                                  request.technician!.user?.name.substring(0, 1).toUpperCase() ?? 'T',
                                  style: const TextStyle(color: Colors.white, fontSize: 20),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      request.technician!.user?.name ?? 'Técnico',
                                      style: const TextStyle(fontWeight: FontWeight.bold),
                                    ),
                                    if (request.technician!.specialty != null)
                                      Text(
                                        request.technician!.specialty!,
                                        style: TextStyle(color: Colors.grey[600], fontSize: 12),
                                      ),
                                    Row(
                                      children: [
                                        const Icon(Icons.star, size: 16, color: Colors.amber),
                                        Text(' ${request.technician!.rating.toStringAsFixed(1)}'),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.phone, color: Colors.green),
                                onPressed: () {},
                              ),
                              IconButton(
                                icon: const Icon(Icons.message, color: Colors.blue),
                                onPressed: () {},
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Detalles del servicio',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        _DetailRow(
                          icon: Icons.directions_car,
                          label: 'Vehículo',
                          value: request.vehicle?.displayName ?? '-',
                        ),
                        _DetailRow(
                          icon: Icons.calendar_today,
                          label: 'Fecha',
                          value: request.createdAt != null
                              ? DateFormat('dd/MM/yyyy HH:mm').format(request.createdAt!)
                              : '-',
                        ),
                        if (request.totalPrice != null)
                          _DetailRow(
                            icon: Icons.attach_money,
                            label: 'Precio total',
                            value: currencyFormat.format(request.totalPrice),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusChip(String status) {
    Color color;
    String label;
    switch (status) {
      case 'pending':
        color = Colors.orange;
        label = 'Pendiente';
        break;
      case 'assigned':
        color = Colors.blue;
        label = 'Asignado';
        break;
      case 'on_way':
        color = Colors.purple;
        label = 'En camino';
        break;
      case 'on_site':
        color = Colors.teal;
        label = 'En sitio';
        break;
      case 'in_progress':
        color = Colors.amber;
        label = 'En proceso';
        break;
      case 'finished':
        color = Colors.green;
        label = 'Finalizado';
        break;
      case 'cancelled':
        color = Colors.red;
        label = 'Cancelado';
        break;
      default:
        color = Colors.grey;
        label = status;
    }
    return Chip(
      label: Text(label, style: const TextStyle(color: Colors.white)),
      backgroundColor: color,
    );
  }

  Widget _buildTimeline(ServiceRequest request) {
    final items = [
      _TimelineItemData('Solicitud creada', request.createdAt, true, true),
      _TimelineItemData('Técnico asignado', null, request.status != 'pending', false),
      _TimelineItemData('En camino', null, ['on_way', 'on_site', 'in_progress', 'finished'].contains(request.status), false),
      _TimelineItemData('En sitio', null, ['on_site', 'in_progress', 'finished'].contains(request.status), false),
      _TimelineItemData('Servicio terminado', request.finishedAt, request.status == 'finished', true),
    ];

    return Column(
      children: items.asMap().entries.map((entry) {
        final index = entry.key;
        final item = entry.value;
        final isLast = index == items.length - 1;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: item.isCompleted ? Colors.green : Colors.grey[300],
                  ),
                ),
                if (!isLast)
                  Container(
                    width: 2,
                    height: 30,
                    color: item.isCompleted ? Colors.green : Colors.grey[300],
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: TextStyle(
                        fontWeight: item.isCompleted ? FontWeight.bold : FontWeight.normal,
                        color: item.isCompleted ? Colors.black : Colors.grey,
                      ),
                    ),
                    if (item.dateTime != null)
                      Text(
                        DateFormat('dd/MM HH:mm').format(item.dateTime!),
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      }).toList(),
    );
  }
}

class _TimelineItemData {
  final String title;
  final DateTime? dateTime;
  final bool isCompleted;
  final bool isLast;

  _TimelineItemData(this.title, this.dateTime, this.isCompleted, this.isLast);
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Colors.grey[600]),
          const SizedBox(width: 8),
          Text('$label: ', style: TextStyle(color: Colors.grey[600])),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}
