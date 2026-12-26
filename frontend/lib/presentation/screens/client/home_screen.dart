import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:geolocator/geolocator.dart';

import '../../../data/models/service_model.dart';
import '../../../data/models/service_request_model.dart';
import '../../../data/models/vehicle_model.dart';
import '../../../core/services/browser_notification.dart';
import '../../../core/utils/format.dart';
import '../../providers/auth_provider.dart';
import '../../providers/service_provider.dart';
import '../../providers/sos_provider.dart';
import '../../themes/app_theme.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/service_icon.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/ui.dart';
import '../../widgets/ui_header.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  Timer? _pollTimer;
  Set<String> _previousStatuses = {};
  bool _isFirstPoll = true;
  bool _sosActivating = false;

  static const _activeStatuses = {
    'pending',
    'assigned',
    'on_way',
    'on_site',
    'in_progress',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    BrowserNotification.ensurePermission();
    _startPolling();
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

    final currentStatuses = (ref.read(serviceRequestsProvider).valueOrNull ?? [])
        .map((r) => '${r.id}:${r.status}')
        .toSet();

    if (!_isFirstPoll) {
      final changed = !currentStatuses.containsAll(_previousStatuses) ||
          currentStatuses.length != _previousStatuses.length;
      if (changed) _showStatusUpdateSnackBar();
    }
    _isFirstPoll = false;
    _previousStatuses = currentStatuses;
  }

  void _showStatusUpdateSnackBar() {
    BrowserNotification.show(
      'RoadAssist',
      body: 'Tus solicitudes han sido actualizadas',
    );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Tus solicitudes han sido actualizadas'),
        backgroundColor: AppColors.primary,
        duration: Duration(seconds: 3),
      ),
    );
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
    final servicesAsync = ref.watch(servicesProvider);
    final vehiclesAsync = ref.watch(vehiclesProvider);
    final user = authState.user;

    final primary = primaryVehicleOf(
      vehiclesAsync.valueOrNull ?? const <Vehicle>[],
      user?.primaryVehicleId,
    );
    final vehicleLabel = primary == null
        ? null
        : '${primary.brand} ${primary.model} · ${primary.plate}';
    final sosContacts = ref.watch(emergencyContactsProvider).valueOrNull ?? const [];
    final sosActive = ref.watch(sosStatusProvider).valueOrNull?.alert != null;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          await Future.wait([
            ref.read(serviceRequestsProvider.notifier).loadRequests(),
            ref.read(servicesProvider.future),
          ]);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            UiHeader(
              name: user?.name.split(' ').first ?? 'Usuario',
              vehicleLabel: vehicleLabel,
              onAvatarTap: () => context.push('/profile'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  UiCircleIconButton(
                    icon: Icons.my_location_rounded,
                    tooltip: 'Mecánicos cerca',
                    onPressed: () => _showSnack('Mecánicos certificados · 24/7'),
                  ),
                  const SizedBox(width: 8),
                  UiCircleIconButton(
                    icon: Icons.notifications_outlined,
                    tooltip: 'Notificaciones',
                    onPressed: () => context.push('/requests'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: _HeroCard(onSolicitar: () => context.push('/request-service')),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: _SosCard(
                contactCount: sosContacts.length,
                active: sosActive,
                activating: _sosActivating,
                onActivate: _openSos,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
              child: _SectionTitle(
                title: 'Servicios para tu moto',
                actionLabel: 'Ver todos',
                onAction: () => context.push('/request-service'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: servicesAsync.when(
                data: (services) => _ServicesGrid(
                  services: services.take(4).toList(),
                  onTap: () => context.push('/request-service'),
                ),
                loading: () => const SkeletonList(),
                error: (e, s) => _InlineError(
                  onRetry: () => ref.invalidate(servicesProvider),
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 24, 16, 0),
              child: _SectionTitle(title: 'Última solicitud'),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: requestsAsync.when(
                data: (requests) {
                  if (requests.isEmpty) {
                    return UiCard(
                      child: Row(
                        children: [
                          const Icon(Icons.inbox_rounded,
                              color: AppColors.inkMuted, size: 28),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Cuando solicites un servicio aparecerá aquí',
                              style: AppTypography.bodySm
                                  .copyWith(color: AppColors.inkMuted),
                            ),
                          ),
                          TextButton(
                            onPressed: () => context.push('/request-service'),
                            child: const Text('Solicitar'),
                          ),
                        ],
                      ),
                    );
                  }
                  final sorted = [...requests]..sort((a, b) => b.id.compareTo(a.id));
                  return _LatestRequestCard(request: sorted.first);
                },
                loading: () => const SkeletonList(),
                error: (e, s) => _InlineError(
                  onRetry: () =>
                      ref.read(serviceRequestsProvider.notifier).loadRequests(),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const AppBottomNav(current: AppTab.inicio),
    );
  }

  /// Activa Moto SOS: exige al menos un contacto de emergencia, pide
  /// confirmación, registra la alerta con la ubicación actual y abre `/sos`.
  Future<void> _openSos() async {
    if (ref.read(sosStatusProvider).valueOrNull?.alert != null) {
      context.push('/sos');
      return;
    }
    final contacts = ref.read(emergencyContactsProvider).valueOrNull ?? const [];
    if (contacts.isEmpty) {
      final go = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Agrega un contacto de emergencia'),
          content: const Text(
            'Para avisar tu ubicación con Moto SOS necesitas al menos un contacto de emergencia.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Agregar contacto'),
            ),
          ],
        ),
      );
      if (go == true && mounted) context.push('/emergency-contacts');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Activar Moto SOS'),
        content: Text(
          'Se registrará tu ubicación y podrás avisar a tus ${contacts.length} '
          '${contacts.length == 1 ? 'contacto de emergencia' : 'contactos de emergencia'} por WhatsApp o SMS.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Activar SOS'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _sosActivating = true);
    var latitude = 4.7110;
    var longitude = -74.0721;
    try {
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        await Geolocator.requestPermission();
      }
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      latitude = pos.latitude;
      longitude = pos.longitude;
    } catch (_) {
      // Sin GPS (web/escritorio): ubicación de respaldo (Medellín).
    }
    try {
      final vehicle = primaryVehicleOf(
        ref.read(vehiclesProvider).valueOrNull ?? const [],
        ref.read(authStateProvider).user?.primaryVehicleId,
      );
      await ref.read(sosRepositoryProvider).activate(
            latitude: latitude,
            longitude: longitude,
            vehicleId: vehicle?.id,
          );
      if (!mounted) return;
      ref.invalidate(sosStatusProvider);
      context.push('/sos');
    } catch (e) {
      if (mounted) {
        _showSnack('No se pudo activar Moto SOS. Intenta de nuevo.');
      }
    } finally {
      if (mounted) setState(() => _sosActivating = false);
    }
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: AppColors.textPrimary),
    );
  }
}

class _HeroCard extends StatelessWidget {
  final VoidCallback onSolicitar;

  const _HeroCard({required this.onSolicitar});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.textPrimary,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppColors.navShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Bloque de media (D5: tile oscuro con icono en vez de foto).
          Container(
            height: 176,
            width: double.infinity,
            color: AppColors.darkCard,
            child: Stack(
              children: [
                const Center(
                  child: Icon(Icons.two_wheeler_rounded,
                      size: 64, color: AppColors.primary),
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.darkCardElevated.withOpacity(0.92),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(color: AppColors.darkCardElevated),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const _Dot(color: AppColors.success),
                        const SizedBox(width: 6),
                        Text(
                          'Mecánicos certificados · 24/7',
                          style: AppTypography.labelSm
                              .copyWith(color: AppColors.onDark),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Asistencia moto 24/7 en tu punto',
                  style: AppTypography.displayLg.copyWith(
                    color: AppColors.onDark,
                    fontSize: 24,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Pinchazos, batería o mecánica ligera. Mecánicos certificados en menos de 15 min.',
                  style: AppTypography.bodySm.copyWith(color: AppColors.onDarkMuted),
                ),
                const SizedBox(height: 16),
                UiPrimaryButton(
                  label: 'Solicitar asistencia ahora',
                  icon: Icons.build_rounded,
                  onPressed: onSolicitar,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SosCard extends StatelessWidget {
  final VoidCallback onActivate;
  final int contactCount;
  final bool active;
  final bool activating;

  const _SosCard({
    required this.onActivate,
    required this.contactCount,
    required this.active,
    this.activating = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.darkCard,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppColors.softShadow,
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.dangerContainer,
              borderRadius: BorderRadius.circular(AppRadius.tile),
            ),
            child: const Icon(Icons.sos_rounded,
                color: AppColors.onDangerContainer, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Moto SOS',
                    style: AppTypography.headlineMd
                        .copyWith(color: AppColors.onDark)),
                const SizedBox(height: 2),
                Text(
                  contactCount == 0
                      ? 'Alerta GPS a tus contactos de emergencia'
                      : 'Alerta GPS a tus $contactCount ${contactCount == 1 ? 'contacto de emergencia' : 'contactos de emergencia'}',
                  style: AppTypography.bodySm
                      .copyWith(color: AppColors.onDarkMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            button: true,
            label: 'Activar Moto SOS',
            child: InkWell(
              onTap: activating ? null : onActivate,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                decoration: BoxDecoration(
                  color: AppColors.darkCardElevated,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(activating
                    ? 'Activando…'
                    : (active ? 'Ver SOS' : 'Activar'),
                    style: AppTypography.labelSm
                        .copyWith(color: AppColors.onDark)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _SectionTitle({required this.title, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(title,
              style: AppTypography.headlineMd
                  .copyWith(color: AppColors.textPrimary)),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    );
  }
}

class _ServicesGrid extends StatelessWidget {
  final List<Service> services;
  final VoidCallback onTap;

  const _ServicesGrid({required this.services, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 0.78,
      children: services.map((service) {
        return UiCard(
          padding: const EdgeInsets.all(12),
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 72,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.textPrimary,
                  borderRadius: BorderRadius.circular(AppRadius.tile),
                ),
                child: Center(
                  child: Icon(serviceIcon(service.name),
                      color: AppColors.primary, size: 32),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                service.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.titleMd.copyWith(color: AppColors.textPrimary),
              ),
              const SizedBox(height: 2),
              Text(
                'Desde ${formatCop(service.basePrice)} · ${service.durationMinutes} min',
                style: AppTypography.bodySm.copyWith(color: AppColors.inkMuted),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _LatestRequestCard extends StatelessWidget {
  final ServiceRequest request;

  const _LatestRequestCard({required this.request});

  bool get _isActive => _HomeScreenState._activeStatuses.contains(request.status);

  @override
  Widget build(BuildContext context) {
    final color = StatusBadge.getColor(request.status);
    return UiCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      onTap: () =>
          context.push(_isActive ? '/track/${request.id}' : '/request/${request.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(AppRadius.tile),
                ),
                child: Icon(StatusBadge.getIcon(request.status),
                    color: color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      request.service?.name ?? 'Servicio',
                      style: AppTypography.titleMd
                          .copyWith(color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${solId(request.id)} · ${request.vehicle?.brand ?? ''} ${request.vehicle?.model ?? ''}',
                      style: AppTypography.bodySm.copyWith(color: AppColors.inkMuted),
                    ),
                  ],
                ),
              ),
              StatusBadge(status: request.status, small: true),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  request.technician?.user?.name != null
                      ? 'Mecánico: ${request.technician!.user!.name}'
                      : 'Sin mecánico asignado',
                  style: AppTypography.bodySm.copyWith(color: AppColors.inkMuted),
                ),
              ),
              if (_isActive)
                TextButton(
                  onPressed: () => context.push('/track/${request.id}'),
                  child: const Text('Seguir en vivo'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  final Color color;

  const _Dot({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 6,
      height: 6,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _InlineError extends StatelessWidget {
  final VoidCallback onRetry;

  const _InlineError({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return UiCard(
      child: Column(
        children: [
          const Icon(Icons.cloud_off_rounded, color: AppColors.inkMuted, size: 40),
          const SizedBox(height: 8),
          Text('No se pudo cargar',
              style: AppTypography.bodySm.copyWith(color: AppColors.inkMuted)),
          const SizedBox(height: 8),
          TextButton(onPressed: onRetry, child: const Text('Reintentar')),
        ],
      ),
    );
  }
}
