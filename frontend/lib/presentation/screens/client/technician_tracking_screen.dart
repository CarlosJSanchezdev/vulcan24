import 'dart:async';
import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:intl/intl.dart';
import '../../providers/service_provider.dart';
import '../../themes/app_theme.dart';
import '../../widgets/contact_actions.dart';
import '../../widgets/status_badge.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/eta.dart';
import '../../../data/models/service_request_model.dart';

class TechnicianTrackingScreen extends ConsumerStatefulWidget {
  final int requestId;

  const TechnicianTrackingScreen({super.key, required this.requestId});

  @override
  ConsumerState<TechnicianTrackingScreen> createState() => _TechnicianTrackingScreenState();
}

class _TechnicianTrackingScreenState extends ConsumerState<TechnicianTrackingScreen>
    with SingleTickerProviderStateMixin {
  final MapController _mapController = MapController();
  Timer? _refreshTimer;

  /// Animación del marcador del técnico: interpola entre la posición anterior y
  /// la nueva para que no "salte" cada 5 s (intervalo del polling).
  late final AnimationController _markerAnimation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4500),
  );
  LatLng? _animFrom;
  LatLng? _animTo;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _refreshTimer = Timer.periodic(const Duration(seconds: 5), (_) => _tick());
  }

  Future<void> _tick() async {
    await ref
        .read(serviceRequestsProvider.notifier)
        .refreshRequest(widget.requestId);
    _checkStopTimer();
    _animateTechnician();
  }

  /// Arranca la interpolación hacia la nueva posición del técnico, si cambió.
  void _animateTechnician() {
    final request = ref.read(serviceRequestsProvider).valueOrNull
        ?.firstWhereOrNull((r) => r.id == widget.requestId);
    final tech = request?.technician;
    if (tech?.latitude == null || tech?.longitude == null) return;

    final target = LatLng(tech!.latitude!, tech.longitude!);
    if (_animTo != null &&
        (_animTo!.latitude - target.latitude).abs() < 1e-7 &&
        (_animTo!.longitude - target.longitude).abs() < 1e-7) {
      return; // sin cambio real
    }

    _animFrom = _currentTechPos(request) ?? target;
    _animTo = target;
    _markerAnimation.forward(from: 0);
  }

  /// Posición del técnico a pintar en este instante (interpolada si anima).
  LatLng? _currentTechPos(ServiceRequest? request) {
    final from = _animFrom;
    final to = _animTo;
    if (from != null && to != null) {
      final t = _markerAnimation.value;
      return LatLng(
        from.latitude + (to.latitude - from.latitude) * t,
        from.longitude + (to.longitude - from.longitude) * t,
      );
    }
    final tech = request?.technician;
    if (tech?.latitude != null && tech?.longitude != null) {
      return LatLng(tech!.latitude!, tech.longitude!);
    }
    return null;
  }

  /// Texto de ETA para la tarjeta del técnico (o `null` si no aplica).
  String? _etaText(ServiceRequest request) {
    final techPos = _currentTechPos(request);
    if (techPos == null) return null;

    switch (request.status) {
      case 'on_site':
        return 'El técnico está en el lugar';
      case 'assigned':
      case 'on_way':
        final eta = Eta.minutes(
          LatLng(request.latitude, request.longitude),
          techPos,
        );
        if (eta == null) return null;
        if (eta == 0) return 'El técnico está llegando';
        return 'Llega en ~$eta min';
      default:
        return null;
    }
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
    _markerAnimation.dispose();
    super.dispose();
  }

  List<Marker> _buildMarkers(ServiceRequest request) {
    final markers = <Marker>[];

    markers.add(Marker(
      point: LatLng(request.latitude, request.longitude),
      width: 40,
      height: 40,
      child: const Tooltip(
        message: 'Tu ubicación',
        child: Icon(
          Icons.location_on,
          color: AppColors.primary,
          size: 40,
        ),
      ),
    ));

    final techPos = _currentTechPos(request);
    if (request.technician != null && techPos != null) {
      markers.add(Marker(
        point: techPos,
        width: 40,
        height: 40,
        child: Tooltip(
          message: request.technician!.user?.name ?? 'Técnico',
          child: const Icon(
            Icons.location_on,
            color: AppColors.success,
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
        title: Text('Seguimiento · ${solId(widget.requestId)}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar seguimiento',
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
        error: (e, s) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.cloud_off_rounded, size: 48, color: AppColors.textSecondary),
                const SizedBox(height: 12),
                Text(
                  e is ApiException ? e.message : 'No se pudo cargar el seguimiento',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => ref
                      .read(serviceRequestsProvider.notifier)
                      .refreshRequest(widget.requestId),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        ),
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
              // El marcador del técnico se interpola entre polls para que no
              // "salte" cada 5 s; solo se reconstruye la capa de marcadores.
              AnimatedBuilder(
                animation: _markerAnimation,
                builder: (_, __) =>
                    MarkerLayer(markers: _buildMarkers(request)),
              ),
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
                                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                                      ),
                                    Row(
                                      children: [
                                        // La nota numérica de al lado ya comunica
                                        // el valor; la estrella es decorativa.
                                        const Icon(Icons.star, size: 16, color: AppColors.rating),
                                        Text(' ${request.technician!.rating.toStringAsFixed(1)}'),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (_etaText(request) != null) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              children: [
                                const Icon(
                                  Icons.access_time,
                                  size: 18,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Expanded(
                                  child: Text(
                                    _etaText(request)!,
                                    style: AppTypography.item,
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const Divider(height: 20),
                          Row(
                            children: [
                              const Text('Contactar', style: AppTypography.label),
                              const Spacer(),
                              // Llamar / SMS / WhatsApp. Antes eran dos botones
                              // con `onPressed: () {}` que no hacían nada.
                              ContactActions(
                                phone: request.technician!.user?.phone,
                                name: request.technician!.user?.name ?? 'el técnico',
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
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => _cancelRequest(),
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Cancelar solicitud'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.onDangerContainer,
                    side: const BorderSide(color: AppColors.dangerContainer),
                    minimumSize: const Size.fromHeight(52),
                    textStyle: AppTypography.labelLg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _cancelRequest() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancelar solicitud'),
        content: const Text('¿Seguro que quieres cancelar la solicitud?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sí, cancelar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = await ref
        .read(serviceRequestsProvider.notifier)
        .cancelRequest(widget.requestId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? 'Solicitud cancelada' : 'No se pudo cancelar'),
        backgroundColor: ok ? AppColors.success : AppColors.danger,
      ),
    );
    if (ok) context.go('/');
  }

  Widget _buildStatusChip(String status) {
    // Delegado en StatusBadge: ver request_detail_screen.dart. La versión
    // anterior duplicaba el mapeo con colores de Material inaccesibles.
    return StatusBadge(status: status);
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
                    color: item.isCompleted ? AppColors.success : AppColors.divider,
                  ),
                ),
                if (!isLast)
                  Container(
                    width: 2,
                    height: 30,
                    color: item.isCompleted ? AppColors.success : AppColors.divider,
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
                        color: item.isCompleted ? Colors.black : AppColors.textSecondary,
                      ),
                    ),
                    if (item.dateTime != null)
                      Text(
                        DateFormat('dd/MM HH:mm').format(item.dateTime!),
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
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
          Icon(icon, size: 20, color: AppColors.textSecondary),
          const SizedBox(width: 8),
          Text('$label: ', style: const TextStyle(color: AppColors.textSecondary)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}
