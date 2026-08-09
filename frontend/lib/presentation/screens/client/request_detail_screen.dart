import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../providers/service_provider.dart';
import '../../../data/models/service_request_model.dart';
import '../../../core/network/api_exception.dart';

class RequestDetailScreen extends ConsumerWidget {
  final int requestId;

  const RequestDetailScreen({super.key, required this.requestId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requestsAsync = ref.watch(serviceRequestsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text('Solicitud #$requestId'),
      ),
      body: requestsAsync.when(
        data: (requests) {
          final request = requests.firstWhere(
            (r) => r.id == requestId,
            orElse: () => throw Exception('Solicitud no encontrada'),
          );
          return _RequestDetailContent(request: request);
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
}

class _RequestDetailContent extends ConsumerWidget {
  final ServiceRequest request;

  const _RequestDetailContent({required this.request});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      _StatusChip(status: request.status),
                    ],
                  ),
                  const Divider(height: 24),
                  _InfoRow(
                    icon: Icons.directions_car,
                    label: 'Vehículo',
                    value: request.vehicle?.displayName ?? '-',
                  ),
                  const SizedBox(height: 12),
                  _InfoRow(
                    icon: Icons.location_on,
                    label: 'Ubicación',
                    value: '${request.latitude.toStringAsFixed(4)}, ${request.longitude.toStringAsFixed(4)}',
                  ),
                  if (request.technician != null) ...[
                    const SizedBox(height: 12),
                    _InfoRow(
                      icon: Icons.person,
                      label: 'Técnico',
                      value: request.technician!.user?.name ?? '-',
                    ),
                  ],
                  if (request.totalPrice != null) ...[
                    const SizedBox(height: 12),
                    _InfoRow(
                      icon: Icons.attach_money,
                      label: 'Precio total',
                      value: currencyFormat.format(request.totalPrice),
                    ),
                  ],
                  if (request.notes != null && request.notes!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _InfoRow(
                      icon: Icons.notes,
                      label: 'Notas',
                      value: request.notes!,
                    ),
                  ],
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
                    'Historial de estados',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _TimelineItem(
                    title: 'Solicitud creada',
                    subtitle: request.createdAt != null
                        ? DateFormat('dd/MM/yyyy HH:mm').format(request.createdAt!)
                        : '',
                    isCompleted: true,
                    isFirst: true,
                  ),
                  _TimelineItem(
                    title: 'Técnico asignado',
                    subtitle: request.technician?.user?.name ?? '',
                    isCompleted: ['assigned', 'on_way', 'on_site', 'in_progress', 'finished']
                        .contains(request.status),
                  ),
                  _TimelineItem(
                    title: 'En camino',
                    subtitle: '',
                    isCompleted: ['on_way', 'on_site', 'in_progress', 'finished']
                        .contains(request.status),
                  ),
                  _TimelineItem(
                    title: 'En sitio',
                    subtitle: '',
                    isCompleted: ['on_site', 'in_progress', 'finished']
                        .contains(request.status),
                  ),
                  _TimelineItem(
                    title: 'Servicio terminado',
                    subtitle: request.finishedAt != null
                        ? DateFormat('dd/MM/yyyy HH:mm').format(request.finishedAt!)
                        : '',
                    isCompleted: request.status == 'finished',
                    isLast: true,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          if (request.technician != null &&
              (request.status == 'assigned' ||
                  request.status == 'on_way' ||
                  request.status == 'on_site' ||
                  request.status == 'in_progress'))
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: () => context.push('/track/${request.id}'),
                icon: const Icon(Icons.map),
                label: const Text('Seguir técnico en tiempo real'),
              ),
            ),
          const SizedBox(height: 12),
          if (request.status == 'pending' || request.status == 'assigned')
            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton(
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Cancelar solicitud'),
                      content: const Text(
                        '¿Está seguro que desea cancelar esta solicitud?',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('No'),
                        ),
                        TextButton(
                          onPressed: () async {
                            Navigator.pop(ctx);
                            final success = await ref.read(serviceRequestsProvider.notifier).cancelRequest(request.id);
                            if (success && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Solicitud cancelada')),
                              );
                            }
                          },
                          child: const Text('Sí, cancelar'),
                        ),
                      ],
                    ),
                  );
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                  side: const BorderSide(color: Colors.red),
                ),
                child: const Text('Cancelar solicitud'),
              ),
            ),
          if (request.status == 'finished' && request.payment == null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: () => context.push('/payment/${request.id}'),
                  icon: const Icon(Icons.payment),
                  label: const Text('Proceder al pago'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String status;

  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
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
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: Colors.grey),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),
              Text(value),
            ],
          ),
        ),
      ],
    );
  }
}

class _TimelineItem extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool isCompleted;
  final bool isFirst;
  final bool isLast;

  const _TimelineItem({
    required this.title,
    required this.subtitle,
    required this.isCompleted,
    this.isFirst = false,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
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
                color: isCompleted ? Colors.green : Colors.grey[300],
              ),
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 30,
                color: isCompleted ? Colors.green : Colors.grey[300],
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
                  title,
                  style: TextStyle(
                    fontWeight: isCompleted ? FontWeight.bold : FontWeight.normal,
                    color: isCompleted ? Colors.black : Colors.grey,
                  ),
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
