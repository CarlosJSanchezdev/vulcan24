import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../providers/auth_provider.dart';
import '../../providers/service_provider.dart';
import '../../../core/network/api_exception.dart';

class AdminHomeScreen extends ConsumerWidget {
  const AdminHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);
    final requestsAsync = ref.watch(serviceRequestsProvider);
    final user = authState.user;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Administración'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await ref.read(authStateProvider.notifier).logout();
              if (context.mounted) {
                context.go('/login');
              }
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(serviceRequestsProvider.notifier).loadRequests(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Card(
                color: Theme.of(context).colorScheme.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 30,
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        child: const Icon(Icons.admin_panel_settings, color: Colors.white, size: 30),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user?.name ?? 'Administrador',
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                            const Text('Panel de control total'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                children: [
                  _AdminCard(
                    icon: Icons.people,
                    title: 'Usuarios',
                    subtitle: 'Gestionar usuarios',
                    color: Colors.blue,
                    onTap: () => context.push('/admin/users'),
                  ),
                  _AdminCard(
                    icon: Icons.build,
                    title: 'Servicios',
                    subtitle: 'Configurar servicios',
                    color: Colors.green,
                    onTap: () => context.push('/admin/services'),
                  ),
                  _AdminCard(
                    icon: Icons.attach_money,
                    title: 'Tarifas',
                    subtitle: 'Gestionar precios',
                    color: Colors.orange,
                    onTap: () => context.push('/admin/tariffs'),
                  ),
                  _AdminCard(
                    icon: Icons.location_city,
                    title: 'Ciudades',
                    subtitle: 'Zonas de cobertura',
                    color: Colors.purple,
                    badge: 'Próximamente',
                    onTap: () => _showComingSoon(context, 'Ciudades'),
                  ),
                  _AdminCard(
                    icon: Icons.analytics,
                    title: 'Reportes',
                    subtitle: 'Estadísticas',
                    color: Colors.teal,
                    badge: 'Próximamente',
                    onTap: () => _showComingSoon(context, 'Reportes'),
                  ),
                  _AdminCard(
                    icon: Icons.settings,
                    title: 'Configuración',
                    subtitle: 'Ajustes generales',
                    color: Colors.grey,
                    badge: 'Próximamente',
                    onTap: () => _showComingSoon(context, 'Configuración'),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              const Text(
                'Actividad Reciente',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              requestsAsync.when(
                data: (requests) {
                  if (requests.isEmpty) {
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Center(
                          child: Text('Sin actividad reciente', style: TextStyle(color: Colors.grey[600])),
                        ),
                      ),
                    );
                  }
                  return Column(
                    children: requests.take(10).map((request) {
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: _getStatusColor(request.status),
                            child: Icon(_getStatusIcon(request.status), color: Colors.white, size: 20),
                          ),
                          title: Text('${request.service?.name ?? 'Servicio'} #${request.id}'),
                          subtitle: Text('${request.user?.name ?? 'Usuario'} - ${request.statusDisplayName}'),
                          trailing: Text(
                            request.createdAt != null ? '${request.createdAt!.day}/${request.createdAt!.month}' : '',
                            style: TextStyle(color: Colors.grey[600], fontSize: 12),
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, s) => Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      const Icon(Icons.cloud_off_rounded, size: 48, color: Colors.grey),
                      const SizedBox(height: 8),
                      const Text(
                        'No pudimos cargar las solicitudes',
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
            ],
          ),
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending': return Colors.orange;
      case 'assigned': return Colors.blue;
      case 'on_way': return Colors.purple;
      case 'on_site': return Colors.teal;
      case 'in_progress': return Colors.amber;
      case 'finished': return Colors.green;
      case 'cancelled': return Colors.red;
      default: return Colors.grey;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status) {
      case 'pending': return Icons.schedule;
      case 'assigned': return Icons.person_pin;
      case 'on_way': return Icons.directions_car;
      case 'on_site': return Icons.location_on;
      case 'in_progress': return Icons.build;
      case 'finished': return Icons.check_circle;
      case 'cancelled': return Icons.cancel;
      default: return Icons.help;
    }
  }
}

class _AdminCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;
  final String? badge;

  const _AdminCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(icon, size: 36, color: color),
                  if (badge != null)
                    Positioned(
                      right: -8,
                      top: -4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.amber.shade700,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          badge!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              Text(subtitle, style: TextStyle(color: Colors.grey[600], fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}

void _showComingSoon(BuildContext context, String feature) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text('$feature: funcionalidad en desarrollo'),
      backgroundColor: Colors.amber.shade700,
      duration: const Duration(seconds: 3),
    ),
  );
}
