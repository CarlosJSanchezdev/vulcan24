import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../providers/service_provider.dart';
import '../../../data/models/service_request_model.dart';
import '../../../core/network/api_exception.dart';

class TechnicianRequestDetailScreen extends ConsumerStatefulWidget {
  final int requestId;

  const TechnicianRequestDetailScreen({super.key, required this.requestId});

  @override
  ConsumerState<TechnicianRequestDetailScreen> createState() =>
      _TechnicianRequestDetailScreenState();
}

class _TechnicianRequestDetailScreenState
    extends ConsumerState<TechnicianRequestDetailScreen> {
  String? _loadingStatus;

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
        title: Text('Solicitud #${widget.requestId}'),
      ),
      body: requestAsync.when(
        data: (request) {
          if (request == null) {
            return const Center(child: Text('Solicitud no encontrada'));
          }
          return _TechnicianRequestContent(
            request: request,
            loadingStatus: _loadingStatus,
            onUpdateStatus: _updateStatus,
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, s) => Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.cloud_off_rounded, size: 48, color: Colors.grey),
              const SizedBox(height: 8),
              const Text(
                'No pudimos cargar la solicitud',
                style: TextStyle(fontWeight: FontWeight.w600),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                e is ApiException ? e.message : 'Verifica tu conexión',
                style: const TextStyle(color: Colors.grey, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _updateStatus(ServiceRequest request, String newStatus) async {
    setState(() => _loadingStatus = newStatus);
    final success = await ref
        .read(serviceRequestsProvider.notifier)
        .updateStatus(request.id, newStatus);
    if (mounted) {
      setState(() => _loadingStatus = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? 'Estado actualizado: ${_statusLabel(newStatus)}'
                : 'Error al actualizar estado',
          ),
          backgroundColor: success ? Colors.green : Colors.red,
        ),
      );
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'on_way':
        return 'En camino';
      case 'on_site':
        return 'En sitio';
      case 'in_progress':
        return 'En proceso';
      case 'finished':
        return 'Finalizado';
      default:
        return status;
    }
  }
}

class _TechnicianRequestContent extends StatelessWidget {
  final ServiceRequest request;
  final String? loadingStatus;
  final Future<void> Function(ServiceRequest, String) onUpdateStatus;

  const _TechnicianRequestContent({
    required this.request,
    required this.loadingStatus,
    required this.onUpdateStatus,
  });

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(symbol: '\$');

    return SingleChildScrollView(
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
                            fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                      _buildStatusChip(request.status),
                    ],
                  ),
                  if (request.service?.description != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      request.service!.description!,
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                  ],
                  const Divider(height: 24),
                  _InfoRow(
                    icon: Icons.person,
                    label: 'Cliente',
                    value: request.user?.name ?? '-',
                  ),
                  const SizedBox(height: 8),
                  _InfoRow(
                    icon: Icons.phone,
                    label: 'Teléfono',
                    value: request.user?.phone ?? '-',
                  ),
                  const SizedBox(height: 8),
                  _InfoRow(
                    icon: Icons.directions_car,
                    label: 'Vehículo',
                    value: request.vehicle?.displayName ?? '-',
                  ),
                  const SizedBox(height: 8),
                  _InfoRow(
                    icon: Icons.location_on,
                    label: 'Ubicación',
                    value:
                        '${request.latitude.toStringAsFixed(4)}, ${request.longitude.toStringAsFixed(4)}',
                  ),
                  if (request.notes != null && request.notes!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _InfoRow(
                      icon: Icons.notes,
                      label: 'Notas',
                      value: request.notes!,
                    ),
                  ],
                  if (request.totalPrice != null) ...[
                    const SizedBox(height: 8),
                    _InfoRow(
                      icon: Icons.attach_money,
                      label: 'Precio',
                      value: currencyFormat.format(request.totalPrice),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Actualizar Estado',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          _buildStatusButtons(context, request.status),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Evidencias del servicio',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {},
                          icon: const Icon(Icons.camera_alt),
                          label: const Text('Antes'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {},
                          icon: const Icon(Icons.camera_alt),
                          label: const Text('Después'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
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
      default:
        color = Colors.grey;
        label = status;
    }
    return Chip(
      label: Text(label, style: const TextStyle(color: Colors.white)),
      backgroundColor: color,
    );
  }

  Widget _buildStatusButtons(BuildContext context, String currentStatus) {
    final buttons = <Widget>[];

    if (currentStatus == 'assigned') {
      buttons.add(
        _StatusButton(
          icon: Icons.directions_car,
          label: 'Iniciar camino',
          color: Colors.purple,
          isLoading: loadingStatus == 'on_way',
          onPressed: () => onUpdateStatus(request, 'on_way'),
        ),
      );
      buttons.add(const SizedBox(height: 12));
    }

    if (currentStatus == 'on_way') {
      buttons.add(
        _StatusButton(
          icon: Icons.location_on,
          label: 'Llegué al sitio',
          color: Colors.teal,
          isLoading: loadingStatus == 'on_site',
          onPressed: () => onUpdateStatus(request, 'on_site'),
        ),
      );
      buttons.add(const SizedBox(height: 12));
    }

    if (currentStatus == 'on_site') {
      buttons.add(
        _StatusButton(
          icon: Icons.build,
          label: 'Iniciar trabajo',
          color: Colors.amber,
          isLoading: loadingStatus == 'in_progress',
          onPressed: () => onUpdateStatus(request, 'in_progress'),
        ),
      );
      buttons.add(const SizedBox(height: 12));
    }

    if (currentStatus == 'in_progress') {
      buttons.add(
        _StatusButton(
          icon: Icons.check_circle,
          label: 'Finalizar servicio',
          color: Colors.green,
          isLoading: loadingStatus == 'finished',
          onPressed: () => onUpdateStatus(request, 'finished'),
        ),
      );
      buttons.add(const SizedBox(height: 12));
    }

    if (buttons.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: Text(
              'Esta solicitud está $currentStatus',
              style: TextStyle(color: Colors.grey[600]),
            ),
          ),
        ),
      );
    }

    return Column(children: buttons);
  }
}

class _StatusButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool isLoading;
  final Future<void> Function() onPressed;

  const _StatusButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.isLoading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton.icon(
        onPressed: isLoading ? null : () => onPressed(),
        icon: isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Icon(icon),
        label: Text(label),
        style: ElevatedButton.styleFrom(backgroundColor: color),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: Colors.grey[600]),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(fontSize: 12, color: Colors.grey[600])),
              Text(value),
            ],
          ),
        ),
      ],
    );
  }
}
