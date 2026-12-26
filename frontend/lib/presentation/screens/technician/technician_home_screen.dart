import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:geolocator/geolocator.dart';
import '../../providers/auth_provider.dart';
import '../../providers/service_provider.dart';
import '../../../core/network/api_exception.dart';
import '../../../data/models/service_request_model.dart';
import '../../../core/services/browser_notification.dart';
import '../../themes/app_theme.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/section_header.dart';
import '../../widgets/ui.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/technician_cards.dart';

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
  bool? _lastServerAvailability;
  int? _acceptingRequestId;
  Timer? _pollTimer;
  Set<int> _previousPendingIds = {};
  bool _isFirstPoll = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // P4 fase 1: aviso del navegador cuando entra una solicitud nueva.
    BrowserNotification.ensurePermission();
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
        BrowserNotification.show(
          'Nueva solicitud disponible',
          body: 'Hay ${newIds.length} solicitud(es) cerca de ti.',
        );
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

    // Sincroniza la disponibilidad con el estado de auth: la hoja rápida del
    // botón central (y el propio toggle) llaman a refreshUser().
    final serverAvailability = user?.technicianAvailability;
    if (!_initialized ||
        (!_isTogglingStatus &&
            serverAvailability != null &&
            serverAvailability != _lastServerAvailability)) {
      _availability = serverAvailability ?? false;
      _lastServerAvailability = serverAvailability;
      _initialized = true;
    }

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () =>
            ref.read(serviceRequestsProvider.notifier).loadRequests(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Semantics(
                    button: true,
                    label: 'Ver perfil',
                    excludeSemantics: true,
                    child: InkWell(
                      onTap: () => context.push('/profile'),
                      customBorder: const CircleBorder(),
                      child: CircleAvatar(
                        radius: 22,
                        backgroundColor: AppColors.textPrimary,
                        child: Text(
                          user?.name.substring(0, 1).toUpperCase() ?? 'T',
                          style: const TextStyle(
                              color: AppColors.onDark,
                              fontWeight: FontWeight.w700,
                              fontSize: 17),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? 'Técnico',
                          style: AppTypography.headlineMd
                              .copyWith(color: AppColors.textPrimary),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: _availability
                                    ? AppColors.success
                                    : AppColors.inkMuted,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _availability ? 'Disponible' : 'Pausado',
                              style: AppTypography.labelSm.copyWith(
                                color: _availability
                                    ? AppColors.success
                                    : AppColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.my_location_rounded),
                    tooltip: 'Actualizar ubicación',
                    onPressed:
                        _isUpdatingLocation ? null : _updateLocation,
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh_rounded),
                    tooltip: 'Actualizar',
                    onPressed: () {
                      ref.read(serviceRequestsProvider.notifier).loadRequests();
                      _pollTick();
                    },
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: AppColors.textPrimary,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  boxShadow: AppColors.navShadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppColors.success,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text('Estado en tiempo real',
                              style: AppTypography.labelSm
                                  .copyWith(color: AppColors.onDarkMuted)),
                        ),
                        Semantics(
                          button: true,
                          label: _availability
                              ? 'Pausar disponibilidad'
                              : 'Reanudar disponibilidad',
                          child: Material(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            child: InkWell(
                              onTap: _isTogglingStatus
                                  ? null
                                  : _toggleAvailability,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 8),
                                child: _isTogglingStatus
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white),
                                      )
                                    : Text(
                                        _availability ? 'Pausar' : 'Reanudar',
                                        style: AppTypography.labelSm.copyWith(
                                            color: AppColors.onDark,
                                            fontWeight: FontWeight.w600),
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text('Listo para asistir motos',
                        style: AppTypography.displayLg
                            .copyWith(color: AppColors.onDark)),
                    const SizedBox(height: 4),
                    Text(
                      'Recibe solicitudes cercanas y acepta las que puedas atender.',
                      style: AppTypography.bodySm
                          .copyWith(color: AppColors.onDarkMuted),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        _DarkMetric(
                          value: requestsAsync.maybeWhen(
                            data: (r) => r
                                .where((e) =>
                                    e.status == 'pending' &&
                                    e.technicianId == null)
                                .length
                                .toString(),
                            orElse: () => '0'),
                          label: 'Disponibles',
                          color: AppColors.primary,
                        ),
                        _DarkMetric(
                          value: requestsAsync.maybeWhen(
                            data: (r) => r
                                .where((e) =>
                                    e.technicianId == user?.technicianId &&
                                    ['on_way', 'on_site', 'in_progress']
                                        .contains(e.status))
                                .length
                                .toString(),
                            orElse: () => '0'),
                          label: 'En curso',
                          color: AppColors.warning,
                        ),
                        _DarkMetric(
                          value: requestsAsync.maybeWhen(
                            data: (r) => r
                                .where((e) =>
                                    e.technicianId == user?.technicianId &&
                                    e.status == 'finished')
                                .length
                                .toString(),
                            orElse: () => '0'),
                          label: 'Hechos',
                          color: AppColors.onDark,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
              child: SectionHeader(
                title: 'Solicitudes disponibles',
                actionLabel: 'Ver todas${_availableCount(requestsAsync)}',
                onAction: () => context.push('/technician/available'),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: requestsAsync.when(
                data: (requests) {
                  final available = requests
                      .where((r) =>
                          r.status == 'pending' && r.technicianId == null)
                      .toList()
                    ..sort((a, b) => a.id.compareTo(b.id));
                  if (available.isEmpty) {
                    return UiCard(
                      child: Column(
                        children: [
                          const Icon(Icons.inbox_rounded,
                              color: AppColors.inkMuted, size: 40),
                          const SizedBox(height: 12),
                          Text('Sin solicitudes disponibles',
                              style: AppTypography.headlineMd
                                  .copyWith(color: AppColors.textPrimary)),
                          const SizedBox(height: 4),
                          Text(
                            'Te avisaremos cuando un cliente solicite un servicio.',
                            textAlign: TextAlign.center,
                            style: AppTypography.bodySm
                                .copyWith(color: AppColors.inkMuted),
                          ),
                        ],
                      ),
                    );
                  }
                  return Column(
                    children: available.take(1).map((request) {
                      return TechnicianAvailableRequestCard(
                        request: request,
                        highlighted: true,
                        isAccepting: _acceptingRequestId == request.id,
                        onAccept: () => _acceptRequest(request.id),
                      );
                    }).toList(),
                  );
                },
                loading: () => const SkeletonList(),
                error: (e, s) => UiCard(
                  child: Row(
                    children: [
                      const Icon(Icons.cloud_off_rounded,
                          color: AppColors.inkMuted, size: 28),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          e is ApiException
                              ? e.message
                              : 'Verifique su internet',
                          style: AppTypography.bodySm
                              .copyWith(color: AppColors.inkMuted),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const AppBottomNav(current: AppTab.inicio),
    );
  }

  String _availableCount(AsyncValue<List<ServiceRequest>> requestsAsync) {
    final n = requestsAsync.maybeWhen(
      data: (requests) => requests
          .where((r) => r.status == 'pending' && r.technicianId == null)
          .length,
      orElse: () => 0,
    );
    return n > 0 ? ' ($n)' : '';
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
      if (mounted) {
        _showSnackBar(
          e is ApiException ? e.message : 'No se pudo actualizar la ubicación',
          isError: true,
        );
      }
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
      _lastServerAvailability = newAvailability;
      // Mantener authState sincronizado para que Inicio y la hoja rápida
      // muestren el mismo estado.
      await ref.read(authStateProvider.notifier).refreshUser();
      _showSnackBar(newAvailability
          ? 'Disponibilidad activada'
          : 'Disponibilidad desactivada');
    } catch (e) {
      _showSnackBar(
        e is ApiException ? e.message : 'No se pudo cambiar la disponibilidad',
        isError: true,
      );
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

class _DarkMetric extends StatelessWidget {
  final String value;
  final String label;
  final Color color;

  const _DarkMetric({
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: AppTypography.headlineLg.copyWith(color: color),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppTypography.labelSm.copyWith(color: AppColors.onDarkMuted),
          ),
        ],
      ),
    );
  }
}
