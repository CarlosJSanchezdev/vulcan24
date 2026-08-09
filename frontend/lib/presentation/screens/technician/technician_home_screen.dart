import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:geolocator/geolocator.dart';
import '../../providers/auth_provider.dart';
import '../../providers/service_provider.dart';
import '../../../data/models/service_request_model.dart';
import '../../../core/network/api_exception.dart';
import '../../themes/app_theme.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/metric_card.dart';
import '../../widgets/section_header.dart';

class TechnicianHomeScreen extends ConsumerStatefulWidget {
  const TechnicianHomeScreen({super.key});

  @override
  ConsumerState<TechnicianHomeScreen> createState() =>
      _TechnicianHomeScreenState();
}

class _TechnicianHomeScreenState extends ConsumerState<TechnicianHomeScreen>
    with WidgetsBindingObserver {
  bool _isUpdatingLocation = false;
  bool _isTogglingStatus = false;
  bool _availability = false;
  bool _initialized = false;
  int? _acceptingRequestId;
  Timer? _pollTimer;
  Set<int> _previousPendingIds = {};
  bool _isFirstPoll = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startPolling();
    _pollTick();
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) => _pollTick());
  }

  void _stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  Future<void> _pollTick() async {
    await ref.read(serviceRequestsProvider.notifier).silentRefresh();
    if (!mounted) return;

    final currentPendingIds = (ref.read(serviceRequestsProvider).valueOrNull ?? [])
        .where((r) => r.status == 'pending' && r.technicianId == null)
        .map((r) => r.id)
        .toSet();

    if (!_isFirstPoll) {
      final newIds = currentPendingIds.difference(_previousPendingIds);
      if (newIds.isNotEmpty) {
        _showSnackBar('Nueva solicitud disponible');
      }
    }
    _isFirstPoll = false;
    _previousPendingIds = currentPendingIds;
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
    final authState = ref.watch(authStateProvider);
    final requestsAsync = ref.watch(serviceRequestsProvider);
    final user = authState.user;

    if (!_initialized) {
      _availability = user?.technicianAvailability ?? false;
      _initialized = true;
    }

    return Scaffold(
      appBar: AppBar(
        leading: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Image.asset(
            'assets/images/icon_black.png',
            height: 36,
          ),
        ),
        leadingWidth: 56,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.success,
              child: Text(
                user?.name.substring(0, 1).toUpperCase() ?? 'T',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user?.name.split(' ').first ?? 'Técnico',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: _availability
                              ? AppColors.success
                              : AppColors.textSecondary,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _availability ? 'Disponible' : 'No disponible',
                        style: TextStyle(
                          fontSize: 12,
                          color: _availability
                              ? AppColors.success
                              : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Actualizar',
            onPressed: () {
              ref.read(serviceRequestsProvider.notifier).loadRequests();
              _pollTick();
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            onPressed: () async {
              await ref.read(authStateProvider.notifier).logout();
              if (context.mounted) context.go('/login');
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () =>
            ref.read(serviceRequestsProvider.notifier).loadRequests(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  MetricCard(
                    icon: Icons.pending_actions_rounded,
                    value: requestsAsync.maybeWhen(
                      data: (r) => r
                          .where((e) =>
                              e.status == 'pending' && e.technicianId == null)
                          .length
                          .toString(),
                      orElse: () => '0'),
                    label: 'Disponibles',
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: 12),
                  MetricCard(
                    icon: Icons.build_rounded,
                    value: requestsAsync.maybeWhen(
                      data: (r) => r
                          .where((e) =>
                              e.technicianId == user?.technicianId &&
                              ['on_way', 'on_site', 'in_progress']
                                  .contains(e.status))
                          .length
                          .toString(),
                      orElse: () => '0'),
                    label: 'En proceso',
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 12),
                  MetricCard(
                    icon: Icons.check_circle_rounded,
                    value: requestsAsync.maybeWhen(
                      data: (r) => r
                          .where((e) =>
                              e.technicianId == user?.technicianId &&
                              e.status == 'finished')
                          .length
                          .toString(),
                      orElse: () => '0'),
                    label: 'Hechos',
                    color: AppColors.success,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: _ActionChip(
                      icon: _isUpdatingLocation
                          ? Icons.hourglass_top_rounded
                          : Icons.my_location_rounded,
                      label: _isUpdatingLocation
                          ? 'Actualizando...'
                          : 'Ubicación',
                      color: AppColors.primary,
                      isLoading: _isUpdatingLocation,
                      onTap: _isUpdatingLocation ? null : _updateLocation,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ActionChip(
                      icon: _availability
                          ? Icons.toggle_on_rounded
                          : Icons.toggle_off_rounded,
                      label: _isTogglingStatus
                          ? 'Cambiando...'
                          : (_availability ? 'Desactivar' : 'Activar'),
                      color: _availability ? AppColors.success : AppColors.secondary,
                      isLoading: _isTogglingStatus,
                      onTap: _isTogglingStatus ? null : _toggleAvailability,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppColors.success,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.success,
                          blurRadius: 4,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'En tiempo real',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.success,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const SectionHeader(title: 'Solicitudes disponibles'),
              const SizedBox(height: 12),
              requestsAsync.when(
                data: (requests) {
                  final available = requests
                      .where((r) =>
                          r.status == 'pending' && r.technicianId == null)
                      .toList();

                  if (available.isEmpty) {
                    return EmptyState(
                      icon: Icons.inbox_rounded,
                      title: 'Sin solicitudes disponibles',
                      subtitle: 'Te avisaremos cuando un cliente solicite un servicio. Mantente atento a las notificaciones.',
                    );
                  }
                  return Column(
                    children: available.map((request) {
                      return _AvailableRequestCard(
                        request: request,
                        isAccepting: _acceptingRequestId == request.id,
                        onAccept: () => _acceptRequest(request.id),
                      );
                    }).toList(),
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, s) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Column(
                    children: [
                      const Icon(Icons.cloud_off_rounded, size: 48, color: Colors.grey),
                      const SizedBox(height: 8),
                      const Text(
                        'Error de conexión',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        e is ApiException ? e.message : 'Verifique su internet',
                        style: const TextStyle(color: Colors.grey, fontSize: 13),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 28),
              const SectionHeader(title: 'Mis solicitudes'),
              const SizedBox(height: 12),
              requestsAsync.when(
                data: (requests) {
                  final myRequests = requests
                      .where((r) =>
                          r.technicianId == user?.technicianId &&
                          ['assigned', 'on_way', 'on_site', 'in_progress']
                              .contains(r.status))
                      .toList();

                  if (myRequests.isEmpty) {
                    return EmptyState(
                      icon: Icons.assignment_outlined,
                      title: 'Sin solicitudes activas',
                      subtitle: 'Acepta una solicitud para comenzar',
                    );
                  }
                  return Column(
                    children: myRequests.map((request) {
                      return _MyRequestCard(
                        request: request,
                        onTap: () =>
                            context.push('/technician/request/${request.id}'),
                      );
                    }).toList(),
                  );
                },
                loading: () => const SizedBox.shrink(),
                error: (e, s) => const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _acceptRequest(int requestId) async {
    setState(() => _acceptingRequestId = requestId);
    final result = await ref
        .read(serviceRequestsProvider.notifier)
        .acceptRequest(requestId);
    if (mounted) {
      setState(() => _acceptingRequestId = null);
      if (result != null) {
        context.push('/technician/request/$requestId');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Error al aceptar la solicitud'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  Future<void> _updateLocation() async {
    setState(() => _isUpdatingLocation = true);
    try {
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        await Geolocator.requestPermission();
      }
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      final user = ref.read(authStateProvider).user;
      if (user?.technicianId == null) {
        _showSnackBar('No se encontró perfil de técnico', isError: true);
        return;
      }
      await ref.read(technicianRepositoryProvider).updateLocation(
            user!.technicianId!,
            position.latitude,
            position.longitude,
          );
      if (mounted) {
        _showSnackBar('Ubicación actualizada');
      }
    } catch (e) {
      if (mounted) _showSnackBar('Error: $e', isError: true);
    }
    if (mounted) setState(() => _isUpdatingLocation = false);
  }

  Future<void> _toggleAvailability() async {
    setState(() => _isTogglingStatus = true);
    try {
      final user = ref.read(authStateProvider).user;
      if (user?.technicianId == null) {
        _showSnackBar('No se encontró perfil de técnico', isError: true);
        return;
      }
      final newAvailability = !_availability;
      await ref.read(technicianRepositoryProvider).updateStatus(
            user!.technicianId!,
            newAvailability,
          );
      setState(() => _availability = newAvailability);
      _showSnackBar(newAvailability
          ? 'Disponibilidad activada'
          : 'Disponibilidad desactivada');
    } catch (e) {
      _showSnackBar('Error: $e', isError: true);
    }
    if (mounted) setState(() => _isTogglingStatus = false);
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.danger : AppColors.success,
      ),
    );
  }
}

class _AvailableRequestCard extends StatelessWidget {
  final ServiceRequest request;
  final bool isAccepting;
  final VoidCallback onAccept;

  const _AvailableRequestCard({
    required this.request,
    required this.isAccepting,
    required this.onAccept,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.warning.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.warning_amber_rounded,
                      color: AppColors.warning,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      request.service?.name ?? 'Servicio',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _InfoChip(
                icon: Icons.person_outline_rounded,
                text: request.user?.name ?? 'Cliente',
              ),
              const SizedBox(height: 6),
              _InfoChip(
                icon: Icons.location_on_outlined,
                text:
                    '${request.latitude.toStringAsFixed(4)}, ${request.longitude.toStringAsFixed(4)}',
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: isAccepting ? null : onAccept,
                  icon: isAccepting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check_circle_rounded),
                  label: Text(isAccepting ? 'Aceptando...' : 'Aceptar solicitud'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MyRequestCard extends StatelessWidget {
  final ServiceRequest request;
  final VoidCallback onTap;

  const _MyRequestCard({required this.request, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: StatusBadge.getColor(request.status).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    StatusBadge.getIcon(request.status),
                    color: StatusBadge.getColor(request.status),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        request.service?.name ?? 'Servicio',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        request.user?.name ?? 'Cliente',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                StatusBadge(status: request.status, small: true),
                const SizedBox(width: 4),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InfoChip({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.textSecondary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

class _ActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool isLoading;
  final VoidCallback? onTap;

  const _ActionChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.isLoading,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withOpacity(0.08),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
