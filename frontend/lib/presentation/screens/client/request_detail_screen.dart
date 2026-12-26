import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import '../../providers/service_provider.dart';
import '../../widgets/contact_actions.dart';
import '../../widgets/evidence_gallery.dart';
import '../../widgets/status_badge.dart';
import '../../../data/models/service_request_model.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/eta.dart';
import '../../themes/app_theme.dart';

class RequestDetailScreen extends ConsumerStatefulWidget {
  final int requestId;

  const RequestDetailScreen({super.key, required this.requestId});

  @override
  ConsumerState<RequestDetailScreen> createState() =>
      _RequestDetailScreenState();
}

class _RequestDetailScreenState extends ConsumerState<RequestDetailScreen>
    with WidgetsBindingObserver {
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startPolling();
  }

  void _startPolling() {
    _pollTimer?.cancel();
    // La trazabilidad (estados) debe reflejarse en vivo mientras el cliente la
    // mira: el técnico avanza on_way → on_site → in_progress → finished. Antes
    // esta pantalla era estática y solo se actualizaba al entrar/salir.
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) => _pollTick());
  }

  void _stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  Future<void> _pollTick() async {
    await ref
        .read(serviceRequestsProvider.notifier)
        .refreshRequest(widget.requestId);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _stopPolling();
    } else if (state == AppLifecycleState.resumed) {
      _startPolling();
      _pollTick();
    }
  }

  @override
  void dispose() {
    _stopPolling();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final requestsAsync = ref.watch(serviceRequestsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text('Solicitud #${widget.requestId}'),
      ),
      body: requestsAsync.when(
        data: (requests) {
          final request = requests.firstWhere(
            (r) => r.id == widget.requestId,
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
              const Icon(Icons.cloud_off_rounded, size: 48, color: AppColors.textSecondary),
              const SizedBox(height: 8),
              const Text(
                'No pudimos cargar la solicitud',
                style: TextStyle(fontWeight: FontWeight.w600),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                e is ApiException ? e.message : 'Verifica tu conexión',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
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
                        style: AppTypography.title,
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
                      // Llamar / SMS / WhatsApp, en la misma fila del técnico.
                      trailing: ContactActions(
                        phone: request.technician!.user?.phone,
                        name: request.technician!.user?.name ?? 'el técnico',
                      ),
                    ),
                    if (_etaText(request) != null) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(
                            Icons.access_time,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _etaText(request)!,
                              style: AppTypography.item,
                            ),
                          ),
                        ],
                      ),
                    ],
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
          if (request.evidences.isNotEmpty) ...[
            const SizedBox(height: 16),
            EvidenceGallery(evidences: request.evidences),
          ],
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
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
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
                  foregroundColor: AppColors.danger,
                  side: const BorderSide(color: AppColors.danger),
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
    // Delegado en StatusBadge: el mapeo de estado -> color estaba duplicado aquí
    // con colores de Material (blanco sobre naranja/ámbar/verde = 1.6-3.7:1).
    return StatusBadge(status: status);
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  /// Acciones que pertenecen a este dato (p. ej. llamar/SMS al técnico).
  /// Van en la misma fila, alineadas a la derecha, para no romper la lectura.
  final Widget? trailing;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(icon, size: 20, color: AppColors.textSecondary),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: AppTypography.label,
              ),
              Text(value, style: AppTypography.item),
            ],
          ),
        ),
        if (trailing != null) trailing!,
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
                color: isCompleted ? AppColors.success : AppColors.divider,
              ),
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 30,
                color: isCompleted ? AppColors.success : AppColors.divider,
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
                  style: AppTypography.item.copyWith(
                    fontWeight: isCompleted ? FontWeight.w700 : FontWeight.w500,
                    color: isCompleted
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                  ),
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    subtitle,
                    style: AppTypography.body,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Texto de ETA del técnico asignado (o `null` si no aplica al estado actual).
String? _etaText(ServiceRequest request) {
  final tech = request.technician;
  if (tech?.latitude == null || tech?.longitude == null) return null;

  switch (request.status) {
    case 'on_site':
      return 'El técnico está en el lugar';
    case 'assigned':
    case 'on_way':
      final eta = Eta.minutes(
        LatLng(request.latitude, request.longitude),
        LatLng(tech!.latitude!, tech.longitude!),
      );
      if (eta == null) return null;
      return eta == 0 ? 'El técnico está llegando' : 'Llega en ~$eta min';
    default:
      return null;
  }
}
