import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/format.dart';
import '../../../data/models/service_request_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/service_provider.dart';
import '../../themes/app_theme.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/ui.dart';
import '../../widgets/ui_header.dart';

/// Pestaña "Solicitudes" del cliente: lista completa con filtros por estado.
class ServiceRequestsScreen extends ConsumerStatefulWidget {
  const ServiceRequestsScreen({super.key});

  @override
  ConsumerState<ServiceRequestsScreen> createState() =>
      _ServiceRequestsScreenState();
}

class _ServiceRequestsScreenState extends ConsumerState<ServiceRequestsScreen> {
  String _filter = 'all';

  static const _activeStatuses = [
    'pending',
    'assigned',
    'on_way',
    'on_site',
    'in_progress',
  ];
  static const _finishedStatuses = ['finished', 'cancelled'];

  @override
  void initState() {
    super.initState();
    if (!ref.read(serviceRequestsProvider).hasValue) {
      Future.microtask(
        () => ref.read(serviceRequestsProvider.notifier).loadRequests(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final requestsAsync = ref.watch(serviceRequestsProvider);
    final name =
        ref.watch(authStateProvider).user?.name.split(' ').first ?? 'Usuario';

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () =>
            ref.read(serviceRequestsProvider.notifier).loadRequests(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            UiHeader(
              name: name,
              trailing: IconButton(
                icon: const Icon(Icons.refresh_rounded),
                tooltip: 'Actualizar',
                onPressed: () =>
                    ref.read(serviceRequestsProvider.notifier).loadRequests(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text('Mis solicitudes',
                  style: AppTypography.displayLg
                      .copyWith(color: AppColors.textPrimary)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Row(
                children: [
                  UiFilterChip(
                    label: 'Todas',
                    selected: _filter == 'all',
                    onTap: () => setState(() => _filter = 'all'),
                  ),
                  const SizedBox(width: 8),
                  UiFilterChip(
                    label: 'Activas',
                    selected: _filter == 'active',
                    onTap: () => setState(() => _filter = 'active'),
                  ),
                  const SizedBox(width: 8),
                  UiFilterChip(
                    label: 'Finalizadas',
                    selected: _filter == 'finished',
                    onTap: () => setState(() => _filter = 'finished'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            requestsAsync.when(
              data: (requests) {
                final sorted = [...requests]..sort((a, b) => b.id.compareTo(a.id));
                final filtered = sorted.where((r) {
                  if (_filter == 'active') return _activeStatuses.contains(r.status);
                  if (_filter == 'finished') return _finishedStatuses.contains(r.status);
                  return true;
                }).toList();
                if (filtered.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 32),
                    child: UiCard(
                      child: Column(
                        children: [
                          const Icon(Icons.inbox_rounded,
                              color: AppColors.inkMuted, size: 40),
                          const SizedBox(height: 12),
                          Text(
                            _filter == 'all'
                                ? 'Sin solicitudes'
                                : 'No hay solicitudes en este filtro',
                            style: AppTypography.headlineMd
                                .copyWith(color: AppColors.textPrimary),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _filter == 'all'
                                ? 'Cuando solicites un servicio aparecerá aquí'
                                : 'Prueba con otro filtro',
                            textAlign: TextAlign.center,
                            style: AppTypography.bodySm
                                .copyWith(color: AppColors.inkMuted),
                          ),
                          if (_filter == 'all') ...[
                            const SizedBox(height: 12),
                            UiPrimaryButton(
                              label: 'Solicitar asistencia',
                              icon: Icons.add_rounded,
                              expanded: false,
                              onPressed: () => context.push('/request-service'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }
                return Column(
                  children: [
                    for (final r in filtered)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                        child: _RequestCard(request: r),
                      ),
                  ],
                );
              },
              loading: () => const Padding(
                padding: EdgeInsets.all(16),
                child: SkeletonList(),
              ),
              error: (e, s) => Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Icon(Icons.cloud_off_rounded,
                        size: 64, color: AppColors.inkMuted),
                    const SizedBox(height: 16),
                    const Text(
                      'No se pudieron cargar las solicitudes',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      e is ApiException ? e.message : 'Verifique su conexión',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    Center(
                      child: OutlinedButton.icon(
                        onPressed: () => ref
                            .read(serviceRequestsProvider.notifier)
                            .loadRequests(),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Reintentar'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const AppBottomNav(current: AppTab.tercera),
    );
  }
}

class _RequestCard extends StatelessWidget {
  final ServiceRequest request;

  const _RequestCard({required this.request});

  @override
  Widget build(BuildContext context) {
    final color = StatusBadge.getColor(request.status);
    final price = request.totalPrice ?? request.service?.basePrice ?? 0;
    return UiCard(
      padding: const EdgeInsets.all(16),
      onTap: () => context.push('/request/${request.id}'),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(AppRadius.tile),
            ),
            child: Icon(StatusBadge.getIcon(request.status), color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  request.service?.name ?? 'Servicio',
                  style: AppTypography.titleMd.copyWith(color: AppColors.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  '${solId(request.id)} · ${request.vehicle?.brand ?? ''} ${request.vehicle?.model ?? ''}',
                  style: AppTypography.bodySm.copyWith(color: AppColors.inkMuted),
                ),
                if (request.technician?.user?.name != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Mecánico: ${request.technician!.user!.name}',
                    style: AppTypography.bodySm.copyWith(color: AppColors.inkMuted),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              StatusBadge(status: request.status, small: true),
              const SizedBox(height: 6),
              Text(
                formatCop(price),
                style: AppTypography.labelSm.copyWith(color: AppColors.textPrimary),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
