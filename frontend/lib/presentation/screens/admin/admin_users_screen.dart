import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/auth_provider.dart';
import '../../../core/network/api_exception.dart';

final adminUsersProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final repository = ref.read(authRepositoryProvider);
  return repository.getUsers();
});

final _roleLabels = {
  'client': 'Cliente',
  'technician': 'Técnico',
  'service_center': 'Centro de servicio',
  'admin': 'Administrador',
};

final _roleColors = {
  'client': Colors.blue,
  'technician': Colors.green,
  'service_center': Colors.purple,
  'admin': Colors.orange,
};

final _roleIcons = {
  'client': Icons.person,
  'technician': Icons.engineering,
  'service_center': Icons.business,
  'admin': Icons.admin_panel_settings,
};

class AdminUsersScreen extends ConsumerStatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  ConsumerState<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends ConsumerState<AdminUsersScreen> {
  int? _changingUserId;

  Future<void> _changeRole(int userId, String newRole) async {
    setState(() => _changingUserId = userId);
    try {
      final repository = ref.read(authRepositoryProvider);
      await repository.updateUserRole(userId, newRole);
      if (mounted) {
        ref.invalidate(adminUsersProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Rol actualizado'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ref.invalidate(adminUsersProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
    if (mounted) {
      setState(() => _changingUserId = null);
    }
  }

  void _showRoleSelector(Map<String, dynamic> user) {
    final currentRole = user['role'] as String;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Cambiar rol de ${user['name']}',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            const Divider(height: 1),
            for (final role in ['client', 'technician', 'service_center'])
              ListTile(
                leading: Icon(
                  role == currentRole ? Icons.radio_button_checked : Icons.radio_button_off,
                  color: role == currentRole ? _roleColors[role] : null,
                ),
                title: Text(_roleLabels[role] ?? role),
                enabled: role != currentRole,
                onTap: role != currentRole
                    ? () {
                        Navigator.pop(ctx);
                        _changeRole(user['id'] as int, role);
                      }
                    : null,
              ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final usersAsync = ref.watch(adminUsersProvider);
    final currentUser = ref.watch(authStateProvider).user;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gestionar Usuarios'),
      ),
      body: usersAsync.when(
        data: (users) {
          if (users.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.people_outline, size: 80, color: Colors.grey),
                  SizedBox(height: 16),
                  Text('No hay usuarios registrados',
                      style: TextStyle(fontSize: 18, color: Colors.grey)),
                ],
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(adminUsersProvider),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: users.length,
              itemBuilder: (context, index) {
                final user = users[index];
                final role = user['role'] as String;
                final isChanging = _changingUserId == user['id'];

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: _roleColors[role] ?? Colors.grey,
                              child: Icon(
                                _roleIcons[role] ?? Icons.person,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    user['name'] ?? 'Sin nombre',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                  Text(
                                    user['email'] ?? '',
                                    style: TextStyle(color: Colors.grey[600], fontSize: 13),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: (_roleColors[role] ?? Colors.grey).withOpacity(0.15),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                _roleLabels[role] ?? role,
                                style: TextStyle(
                                  color: _roleColors[role] ?? Colors.grey,
                                  fontWeight: FontWeight.w500,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: (isChanging || user['id'] == currentUser?.id)
                                  ? null
                                  : () => _showRoleSelector(user),
                              icon: isChanging
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Icon(Icons.swap_horiz, size: 18),
                              label: Text(
                                isChanging
                                    ? 'Cambiando...'
                                    : (user['id'] == currentUser?.id
                                        ? 'Tu rol'
                                        : 'Cambiar rol'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, s) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.cloud_off_rounded, size: 64, color: Colors.grey),
                const SizedBox(height: 16),
                const Text(
                  'No pudimos cargar los usuarios',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  e is ApiException ? e.message : 'Verifica tu conexión e intenta de nuevo',
                  style: const TextStyle(color: Colors.grey),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: () => ref.invalidate(adminUsersProvider),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
