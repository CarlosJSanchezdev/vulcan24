import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../providers/auth_provider.dart';
import '../../themes/app_theme.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/ui.dart';
import '../../widgets/ui_header.dart';

final adminUsersProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final repository = ref.read(authRepositoryProvider);
  return repository.getUsers();
});

const _roleLabels = {
  'client': 'Motociclista (Cliente)',
  'technician': 'Mecánico certificado',
  'service_center': 'Centro de servicio',
  'admin': 'Administrador',
};

const _roleBackgrounds = {
  'client': AppColors.primaryContainer,
  'technician': AppColors.successContainer,
  'service_center': AppColors.purpleLight,
  'admin': AppColors.warningContainer,
};

const _roleForegrounds = {
  'client': AppColors.onPrimaryContainer,
  'technician': AppColors.onSuccessContainer,
  'service_center': AppColors.purple,
  'admin': AppColors.onWarningContainer,
};

const _roleIcons = {
  'client': Icons.two_wheeler_rounded,
  'technician': Icons.engineering_rounded,
  'service_center': Icons.business_rounded,
  'admin': Icons.admin_panel_settings_rounded,
};

const _roleDescriptions = {
  'client': 'Solicita asistencia, gestiona sus motos y activa Moto SOS.',
  'technician': 'Recibe solicitudes cercanas y atiende asistencias en ruta.',
  'service_center': 'Opera servicios y atención de red.',
  'admin': 'Control total de usuarios, catálogo de servicios y tarifas.',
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
      await ref.read(authRepositoryProvider).updateUserRole(userId, newRole);
      if (mounted) {
        ref.invalidate(adminUsersProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Rol actualizado'), backgroundColor: AppColors.success),
        );
      }
    } catch (e) {
      if (mounted) {
        ref.invalidate(adminUsersProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is ApiException ? e.message : 'No se pudo cambiar el rol',
            ),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
    if (mounted) setState(() => _changingUserId = null);
  }

  Future<void> _showRoleSelector(Map<String, dynamic> user) async {
    final currentRole = user['role'] as String;
    final selected = await showDialog<String>(
      context: context,
      barrierColor: AppColors.scrim,
      builder: (ctx) => _RoleDialog(
        userId: user['id'] as int? ?? 0,
        userName: user['name'] as String? ?? 'Usuario',
        userEmail: user['email'] as String? ?? '',
        currentRole: currentRole,
      ),
    );
    if (selected != null && selected != currentRole && mounted) {
      _changeRole(user['id'] as int, selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final usersAsync = ref.watch(adminUsersProvider);
    final currentUser = ref.watch(authStateProvider).user;

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          AdminTopHeader(
            onProfile: () => context.push('/profile'),
            onLogout: () async {
              await ref.read(authStateProvider.notifier).logout();
              if (context.mounted) context.go('/login');
            },
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Gestionar usuarios',
                          style: AppTypography.headlineMd
                              .copyWith(color: AppColors.textPrimary)),
                      Text('Roles y mecánicos de la plataforma',
                          style: AppTypography.bodySm
                              .copyWith(color: AppColors.inkMuted)),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.refresh_rounded),
                  tooltip: 'Actualizar',
                  onPressed: () => ref.invalidate(adminUsersProvider),
                ),
              ],
            ),
          ),
          usersAsync.when(
            data: (users) {
              if (users.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(32),
                  child: UiCard(
                    child: Column(
                      children: [
                        const Icon(Icons.group_outlined,
                            color: AppColors.inkMuted, size: 40),
                        const SizedBox(height: 12),
                        Text('No hay usuarios registrados',
                            style: AppTypography.headlineMd
                                .copyWith(color: AppColors.textPrimary)),
                      ],
                    ),
                  ),
                );
              }
              return Column(
                children: [
                  for (final user in users)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: _UserCard(
                        user: user,
                        isSelf: user['id'] == currentUser?.id,
                        isChanging: _changingUserId == user['id'],
                        onChangeRole: () => _showRoleSelector(user),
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
                    'No pudimos cargar los usuarios',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    e is ApiException ? e.message : 'Verifica tu conexión',
                    style: const TextStyle(color: AppColors.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: OutlinedButton.icon(
                      onPressed: () => ref.invalidate(adminUsersProvider),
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
      bottomNavigationBar: const AppBottomNav(current: AppTab.segunda),
    );
  }
}

class _UserCard extends StatelessWidget {
  final Map<String, dynamic> user;
  final bool isSelf;
  final bool isChanging;
  final VoidCallback onChangeRole;

  const _UserCard({
    required this.user,
    required this.isSelf,
    required this.isChanging,
    required this.onChangeRole,
  });

  @override
  Widget build(BuildContext context) {
    final role = user['role'] as String;
    final bg = _roleBackgrounds[role] ?? AppColors.surfaceContainer;
    final fg = _roleForegrounds[role] ?? AppColors.onSurfaceContainer;
    return UiCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(AppRadius.tile),
                ),
                child: Icon(_roleIcons[role] ?? Icons.person_rounded,
                    color: fg, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(user['name'] ?? 'Sin nombre',
                        style: AppTypography.titleMd),
                    const SizedBox(height: 2),
                    Text(user['email'] ?? '',
                        style: AppTypography.bodySm
                            .copyWith(color: AppColors.inkMuted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              UiBadge(
                label: _roleLabels[role] ?? role,
                background: bg,
                foreground: fg,
              ),
              if (isSelf)
                const UiBadge(
                  label: 'Tu rol actual',
                  background: AppColors.surfaceContainer,
                  foreground: AppColors.onSurfaceContainer,
                )
              else
                TextButton.icon(
                  onPressed: isChanging ? null : onChangeRole,
                  icon: isChanging
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.swap_horiz_rounded, size: 18),
                  label: Text(isChanging ? 'Cambiando…' : 'Cambiar rol'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RoleDialog extends StatefulWidget {
  final int userId;
  final String userName;
  final String userEmail;
  final String currentRole;

  const _RoleDialog({
    required this.userId,
    required this.userName,
    required this.userEmail,
    required this.currentRole,
  });

  @override
  State<_RoleDialog> createState() => _RoleDialogState();
}

class _RoleDialogState extends State<_RoleDialog> {
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final roles = _roleLabels.keys
        .where((r) => r != widget.currentRole)
        .toList();
    final initial = widget.userName.trim().isEmpty
        ? 'U'
        : widget.userName.trim().substring(0, 1).toUpperCase();
    return UiDialogShell(
      chip: 'Permisos de cuenta',
      title: 'Cambiar rol',
      onClose: () => Navigator.pop(context),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.input),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: AppColors.textPrimary,
                  child: Text(
                    initial,
                    style: const TextStyle(
                      color: AppColors.onDark,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.userName, style: AppTypography.titleMd),
                      const SizedBox(height: 2),
                      Text(widget.userEmail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySm
                              .copyWith(color: AppColors.inkMuted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text('Selecciona el nuevo rol',
              style: AppTypography.labelSm.copyWith(
                  color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          for (final role in roles) ...[
            UiOptionCard(
              title: _roleLabels[role] ?? role,
              description: _roleDescriptions[role] ?? '',
              selected: _selected == role,
              onTap: () => setState(() => _selected = role),
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 6),
          UiModalActions(
            confirmLabel: 'Confirmar cambio',
            onCancel: () => Navigator.pop(context),
            onConfirm: _selected == null
                ? null
                : () => Navigator.pop(context, _selected),
          ),
        ],
      ),
    );
  }
}
