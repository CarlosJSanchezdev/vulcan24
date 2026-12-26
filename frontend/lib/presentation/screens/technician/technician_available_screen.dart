import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../providers/auth_provider.dart';
import '../../../data/models/service_model.dart';
import '../../../data/models/service_request_model.dart';
import '../../providers/service_provider.dart';
import '../../themes/app_theme.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/service_icon.dart';
import '../../widgets/technician_cards.dart';
import '../../widgets/ui.dart';
import '../../widgets/ui_header.dart';

/// Pestaña "Disponibles" del técnico: solicitudes pendientes sin asignar.
class TechnicianAvailableScreen extends ConsumerStatefulWidget {
  const TechnicianAvailableScreen({super.key});

  @override
  ConsumerState<TechnicianAvailableScreen> createState() =>
      _TechnicianAvailableScreenState();
}

class _TechnicianAvailableScreenState
    extends ConsumerState<TechnicianAvailableScreen> {
  int? _acceptingRequestId;
  String _filter = 'Todas';

  @override
  void initState() {
    super.initState();
    if (!ref.read(serviceRequestsProvider).hasValue) {
      Future.microtask(
        () => ref.read(serviceRequestsProvider.notifier).loadRequests(),
      );
    }
  }

  String _totalAssigned(AsyncValue<List<ServiceRequest>> requestsAsync) {
    final n = requestsAsync.maybeWhen(
      data: (requests) => requests
          .where((r) => r.status == 'pending' && r.technicianId == null)
          .length,
      orElse: () => 0,
    );
    return n > 0 ? ' ($n)' : '';
  }

  List<String> _categories(List<Service> services) {
    // Orden preferente del diseño (Pinchazos, Batería, Grúa moto) y luego el
    // resto de categorías presentes en el catálogo; máximo 3 chips.
    const preferred = ['Pinchazos', 'Batería', 'Grúa moto', 'Llantas'];
    final available = services.map((s) => serviceShortName(s.name)).toSet();
    final out = <String>[];
    for (final c in preferred) {
      if (available.contains(c)) out.add(c);
      if (out.length >= 3) break;
    }
    for (final c in available) {
      if (out.length >= 3) break;
      if (!out.contains(c)) out.add(c);
    }
    return out;
  }

  Future<void> _acceptRequest(int requestId) async {
    setState(() => _acceptingRequestId = requestId);
    final result = await ref
        .read(serviceRequestsProvider.notifier)
        .acceptRequest(requestId);
    if (!mounted) return;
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

  @override
  Widget build(BuildContext context) {
    final requestsAsync = ref.watch(serviceRequestsProvider);
    final services = ref.watch(servicesProvider).valueOrNull ?? const [];
    final name =
        ref.watch(authStateProvider).user?.name.split(' ').first ?? 'Técnico';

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
              child: Row(
                children: [
                  Expanded(
                    child: Text('Solicitudes disponibles',
                        style: AppTypography.displayLg
                            .copyWith(color: AppColors.textPrimary)),
                  ),
                  _CountBadge(
                    count: requestsAsync.maybeWhen(
                      data: (requests) => requests
                          .where((r) =>
                              r.status == 'pending' && r.technicianId == null)
                          .length,
                      orElse: () => 0,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    UiFilterChip(
                      label:
                          'Todas${_totalAssigned(requestsAsync)}',
                      selected: _filter == 'Todas',
                      onTap: () => setState(() => _filter = 'Todas'),
                    ),
                    for (final cat in _categories(services)) ...[
                      const SizedBox(width: 8),
                      UiFilterChip(
                        label: cat,
                        selected: _filter == cat,
                        onTap: () => setState(() => _filter = cat),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            requestsAsync.when(
              data: (requests) {
                final available = requests
                    .where((r) =>
                        r.status == 'pending' &&
                        r.technicianId == null &&
                        (_filter == 'Todas' ||
                            serviceShortName(r.service?.name) == _filter))
                    .toList()
                  ..sort((a, b) => a.id.compareTo(b.id));
                if (available.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 32),
                    child: UiCard(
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
                    ),
                  );
                }
                return Column(
                  children: [
                    for (var i = 0; i < available.length; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: TechnicianAvailableRequestCard(
                          request: available[i],
                          highlighted: i == 0,
                          isAccepting: _acceptingRequestId == available[i].id,
                          onAccept: () => _acceptRequest(available[i].id),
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
      bottomNavigationBar: const AppBottomNav(current: AppTab.segunda),
    );
  }
}

class _CountBadge extends StatelessWidget {
  final int count;

  const _CountBadge({required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.primaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        '$count',
        semanticsLabel: '$count solicitudes disponibles',
        style: AppTypography.labelSm
            .copyWith(color: AppColors.onPrimaryContainer),
      ),
    );
  }
}
