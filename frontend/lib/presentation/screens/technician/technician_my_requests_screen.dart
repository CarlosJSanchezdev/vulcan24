import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/services/contact_service.dart';
import '../../../core/utils/format.dart';
import '../../../data/models/service_request_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/service_provider.dart';
import '../../themes/app_theme.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/service_icon.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/ui.dart';
import '../../widgets/ui_header.dart';

/// Pestaña "Mis servicios" del técnico: en curso ahora y completados hoy.
class TechnicianMyRequestsScreen extends ConsumerStatefulWidget {
  const TechnicianMyRequestsScreen({super.key});

  @override
  ConsumerState<TechnicianMyRequestsScreen> createState() =>
      _TechnicianMyRequestsScreenState();
}

class _TechnicianMyRequestsScreenState
    extends ConsumerState<TechnicianMyRequestsScreen> {
  static const _inProgress = {'assigned', 'on_way', 'on_site', 'in_progress'};
  int? _completingId;

  @override
  void initState() {
    super.initState();
    if (!ref.read(serviceRequestsProvider).hasValue) {
      Future.microtask(
        () => ref.read(serviceRequestsProvider.notifier).loadRequests(),
      );
    }
  }

  Future<void> _markCompleted(int id) async {
    setState(() => _completingId = id);
    final ok = await ref
        .read(serviceRequestsProvider.notifier)
        .updateStatus(id, 'finished');
    if (!mounted) return;
    setState(() => _completingId = null);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? 'Servicio marcado como completado' : 'No se pudo completar'),
        backgroundColor: ok ? AppColors.success : AppColors.danger,
      ),
    );
  }

  bool _isToday(DateTime? dt) {
    if (dt == null) return false;
    final now = DateTime.now();
    return dt.year == now.year && dt.month == now.month && dt.day == now.day;
  }

  @override
  Widget build(BuildContext context) {
    final requestsAsync = ref.watch(serviceRequestsProvider);
    final user = ref.watch(authStateProvider).user;
    final name = user?.name.split(' ').first ?? 'Técnico';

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
              child: Text('Mis servicios',
                  style: AppTypography.displayLg
                      .copyWith(color: AppColors.textPrimary)),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
              child: requestsAsync.maybeWhen(
                data: (requests) {
                  final active = requests
                      .where((r) =>
                          r.technicianId == user?.technicianId &&
                          _inProgress.contains(r.status))
                      .toList()
                    ..sort((a, b) => b.id.compareTo(a.id));
                  return Row(
                    children: [
                      Expanded(
                        child: Text('En curso ahora',
                            style: AppTypography.headlineMd
                                .copyWith(color: AppColors.textPrimary)),
                      ),
                      if (active.isNotEmpty)
                        StatusBadge(status: active.first.status, small: true),
                    ],
                  );
                },
                orElse: () => Text('En curso ahora',
                    style: AppTypography.headlineMd
                        .copyWith(color: AppColors.textPrimary)),
              ),
            ),
              const SizedBox(height: 12),
            requestsAsync.when(
              data: (requests) {
                final active = requests
                    .where((r) =>
                        r.technicianId == user?.technicianId &&
                        _inProgress.contains(r.status))
                    .toList()
                  ..sort((a, b) => b.id.compareTo(a.id));
                final completedToday = requests
                    .where((r) =>
                        r.technicianId == user?.technicianId &&
                        r.status == 'finished' &&
                        _isToday(r.finishedAt))
                    .toList()
                  ..sort((a, b) => b.id.compareTo(a.id));

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (active.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: UiCard(
                          child: Text(
                            'Sin servicios en curso. Acepta una solicitud para comenzar.',
                            style: AppTypography.bodySm
                                .copyWith(color: AppColors.inkMuted),
                          ),
                        ),
                      )
                    else
                      for (final r in active)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                          child: _ActiveServiceCard(
                            request: r,
                            completing: _completingId == r.id,
                            onComplete: () => _markCompleted(r.id),
                            onTap: () => context
                                .push('/technician/request/${r.id}'),
                          ),
                        ),
                    const SizedBox(height: 20),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                      child: Text('Completados hoy',
                          style: AppTypography.headlineMd
                              .copyWith(color: AppColors.textPrimary)),
                    ),
                    const SizedBox(height: 12),
                    if (completedToday.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: UiCard(
                          child: Text(
                            'Aún no has completado servicios hoy.',
                            style: AppTypography.bodySm
                                .copyWith(color: AppColors.inkMuted),
                          ),
                        ),
                      )
                    else
                      for (final r in completedToday)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                          child: UiCard(
                            padding: const EdgeInsets.all(14),
                            onTap: () =>
                                context.push('/technician/request/${r.id}'),
                            child: Row(
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: AppColors.successContainer,
                                      borderRadius:
                                          BorderRadius.circular(AppRadius.tile),
                                    ),
                                    child: const Icon(Icons.check_rounded,
                                        color: AppColors.onSuccessContainer,
                                        size: 20),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(r.service?.name ?? 'Servicio',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTypography.titleMd),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${solId(r.id)}${r.vehicle != null ? ' · ${r.vehicle!.brand} ${r.vehicle!.model}' : ''}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.bodySm
                                              .copyWith(color: AppColors.inkMuted),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    formatCop(r.totalPrice ??
                                        r.service?.basePrice ??
                                        0),
                                    style: AppTypography.labelLg.copyWith(
                                        color: AppColors.textPrimary),
                                  ),
                                ],
                              ),
                            ),
                          ),
                  ],
                );
              },
              loading: () =>
                  const Padding(padding: EdgeInsets.all(16), child: SkeletonList()),
              error: (e, s) => Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Icon(Icons.cloud_off_rounded,
                        size: 64, color: AppColors.inkMuted),
                    const SizedBox(height: 16),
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

class _ActiveServiceCard extends StatelessWidget {
  final ServiceRequest request;
  final bool completing;
  final VoidCallback onComplete;
  final VoidCallback onTap;

  const _ActiveServiceCard({
    required this.request,
    required this.completing,
    required this.onComplete,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final category = serviceShortName(request.service?.name);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.textPrimary,
          borderRadius: BorderRadius.circular(AppRadius.card),
          boxShadow: AppColors.navShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 56,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      category,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelSm
                          .copyWith(color: AppColors.onDarkMuted),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        request.service?.name ?? 'Servicio',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.headlineMd
                            .copyWith(color: AppColors.onDark),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${solId(request.id)}${request.vehicle != null ? ' · ${request.vehicle!.brand} ${request.vehicle!.model} · ${request.vehicle!.plate}' : ''}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySm
                            .copyWith(color: AppColors.onDarkMuted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  formatCop(
                      request.totalPrice ?? request.service?.basePrice ?? 0),
                  style: AppTypography.headlineMd
                      .copyWith(color: AppColors.onDark),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.darkCard,
                borderRadius: BorderRadius.circular(AppRadius.tile),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: 96,
                        child: Text('Motociclista',
                            style: AppTypography.labelSm
                                .copyWith(color: AppColors.onDarkMuted)),
                      ),
                      Expanded(
                        child: Text(
                          request.user?.name ?? 'Cliente',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelLg
                              .copyWith(color: AppColors.onDark),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      SizedBox(
                        width: 96,
                        child: Text('Ubicación',
                            style: AppTypography.labelSm
                                .copyWith(color: AppColors.onDarkMuted)),
                      ),
                      Expanded(
                        child: Text(
                          '${request.latitude.toStringAsFixed(4)}, ${request.longitude.toStringAsFixed(4)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelLg
                              .copyWith(color: AppColors.onDark),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _CallButton(phone: request.user?.phone, name: request.user?.name ?? 'Cliente'),
                const SizedBox(width: 10),
                Expanded(
                  child: UiPrimaryButton(
                    label: completing ? 'Completando…' : 'Marcar completado',
                    loading: completing,
                    onPressed: completing ? null : onComplete,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CallButton extends StatelessWidget {
  final String? phone;
  final String name;

  const _CallButton({required this.phone, required this.name});

  @override
  Widget build(BuildContext context) {
    final hasPhone = phone != null && phone!.trim().isNotEmpty;
    return Semantics(
      button: true,
      label: 'Llamar a $name',
      child: Material(
        color: AppColors.darkCardElevated,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: InkWell(
          onTap: hasPhone
              ? () async {
                  final ok = await ContactService.call(phone!);
                  if (!ok && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('No se pudo abrir el marcador'),
                        backgroundColor: AppColors.textPrimary,
                      ),
                    );
                  }
                }
              : null,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.phone_rounded,
                    size: 16,
                    color: hasPhone ? AppColors.onDark : AppColors.onDarkMuted),
                const SizedBox(width: 6),
                Text('Llamar',
                    style: AppTypography.labelSm.copyWith(
                        color:
                            hasPhone ? AppColors.onDark : AppColors.onDarkMuted,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
