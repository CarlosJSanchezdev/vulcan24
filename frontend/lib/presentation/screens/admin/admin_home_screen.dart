import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers/auth_provider.dart';
import '../../themes/app_theme.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/ui.dart';

/// Panel de administración (rediseño Stitch): hero oscuro + módulos.
class AdminHomeScreen extends ConsumerWidget {
  const AdminHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).user;

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 22,
                  backgroundColor: AppColors.textPrimary,
                  child: Text(
                    'A',
                    style: TextStyle(
                      color: AppColors.onDark,
                      fontWeight: FontWeight.w700,
                      fontSize: 17,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Administración',
                          style: AppTypography.headlineMd
                              .copyWith(color: AppColors.textPrimary)),
                      Text('Panel de control RoadAssist',
                          style: AppTypography.bodySm
                              .copyWith(color: AppColors.inkMuted)),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.person_outline_rounded),
                  tooltip: 'Perfil',
                  onPressed: () => context.push('/profile'),
                ),
                IconButton(
                  icon: const Icon(Icons.logout_rounded),
                  tooltip: 'Cerrar sesión',
                  onPressed: () async {
                    await ref.read(authStateProvider.notifier).logout();
                    if (context.mounted) context.go('/login');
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
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.darkCardElevated,
                      borderRadius: BorderRadius.circular(AppRadius.tile),
                    ),
                    child: const Icon(Icons.admin_panel_settings_rounded,
                        color: AppColors.primary, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? 'Administrador',
                          style: AppTypography.headlineMd
                              .copyWith(color: AppColors.onDark),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Panel de control total · Moto',
                          style: AppTypography.bodySm
                              .copyWith(color: AppColors.onDarkMuted),
                        ),
                      ],
                    ),
                  ),
                  const UiBadge(
                    label: '24/7',
                    background: AppColors.successContainer,
                    foreground: AppColors.onSuccessContainer,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.15,
              children: [
                _AdminCard(
                  icon: Icons.group_rounded,
                  title: 'Usuarios',
                  subtitle: 'Gestionar roles y mecánicos',
                  background: AppColors.primaryContainer,
                  foreground: AppColors.onPrimaryContainer,
                  onTap: () => context.push('/admin/users'),
                ),
                _AdminCard(
                  icon: Icons.build_rounded,
                  title: 'Servicios',
                  subtitle: 'Catálogo y tarifas moto',
                  background: AppColors.successContainer,
                  foreground: AppColors.onSuccessContainer,
                  onTap: () => context.push('/admin/services'),
                ),
                _AdminCard(
                  icon: Icons.local_offer_rounded,
                  title: 'Tarifas',
                  subtitle: 'Reglas dinámicas',
                  background: AppColors.warningContainer,
                  foreground: AppColors.onWarningContainer,
                  onTap: () => context.push('/admin/tariffs'),
                ),
                _AdminCard(
                  icon: Icons.location_city_rounded,
                  title: 'Ciudades',
                  subtitle: 'Zonas de cobertura',
                  background: AppColors.purpleLight,
                  foreground: AppColors.purple,
                  soon: true,
                  onTap: () => _showComingSoon(context, 'Ciudades'),
                ),
                _AdminCard(
                  icon: Icons.bar_chart_rounded,
                  title: 'Reportes',
                  subtitle: 'Métricas y tiempos',
                  background: AppColors.tealLight,
                  foreground: AppColors.teal,
                  soon: true,
                  onTap: () => _showComingSoon(context, 'Reportes'),
                ),
                _AdminCard(
                  icon: Icons.settings_rounded,
                  title: 'Ajustes',
                  subtitle: 'Parámetros globales',
                  background: AppColors.surfaceContainer,
                  foreground: AppColors.onSurfaceContainer,
                  soon: true,
                  onTap: () => _showComingSoon(context, 'Ajustes'),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: const AppBottomNav(current: AppTab.inicio),
    );
  }
}

class _AdminCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;
  final bool soon;

  const _AdminCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.background,
    required this.foreground,
    required this.onTap,
    this.soon = false,
  });

  @override
  Widget build(BuildContext context) {
    return UiCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(AppRadius.tile),
                ),
                child: Icon(icon, color: foreground, size: 22),
              ),
              const Spacer(),
              if (soon)
                const UiBadge(
                  label: 'Pronto',
                  background: AppColors.warningContainer,
                  foreground: AppColors.onWarningContainer,
                ),
            ],
          ),
          const Spacer(),
          Text(title,
              style: AppTypography.titleMd
                  .copyWith(color: AppColors.textPrimary)),
          const SizedBox(height: 2),
          Text(subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodySm.copyWith(color: AppColors.inkMuted)),
        ],
      ),
    );
  }
}

void _showComingSoon(BuildContext context, String feature) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text('$feature: funcionalidad en desarrollo'),
      backgroundColor: AppColors.textPrimary,
      duration: const Duration(seconds: 3),
    ),
  );
}
