import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/auth_provider.dart';
import '../themes/app_theme.dart';
import 'technician_quick_sheet.dart';

/// Pestañas de la barra inferior. Etiqueta, icono, ruta y acción central
/// dependen del rol (rediseño Stitch):
///   cliente → Inicio · Motos · [add] · Solicitudes · Perfil
///   técnico → Inicio · Disponibles · [my_location] · Mis servicios · Perfil
///   admin   → Inicio · Usuarios · [local_offer] · Servicios · Perfil
///   centro  → Inicio · Perfil (sin acción central)
enum AppTab { inicio, segunda, tercera, perfil }

class _TabSpec {
  final AppTab tab;
  final String route;
  final String label;
  final IconData icon;
  final IconData activeIcon;

  const _TabSpec({
    required this.tab,
    required this.route,
    required this.label,
    required this.icon,
    required this.activeIcon,
  });
}

class _CenterSpec {
  final String semanticsLabel;
  final IconData icon;
  final VoidCallback onTap;

  const _CenterSpec({
    required this.semanticsLabel,
    required this.icon,
    required this.onTap,
  });
}

class _NavConfig {
  final List<_TabSpec> left;
  final List<_TabSpec> right;
  final _CenterSpec? center;

  const _NavConfig({this.left = const [], this.right = const [], this.center});
}

/// Barra de navegación inferior (pill flotante) del rediseño Stitch.
///
/// Se coloca en `Scaffold.bottomNavigationBar`. El [role] es opcional: en la app
/// se lee de `authStateProvider`; los tests pueden pasarlo explícitamente.
///
/// Visible en todos los anchos: en escritorio la app es una columna centrada de
/// 448 px y la barra sigue abajo (D2). El centro es una **acción** (FAB), no una
/// pestaña; la pestaña activa se distingue por icono relleno + color (el relleno
/// del icono es la señal de forma, no solo color).
class AppBottomNav extends ConsumerWidget {
  final AppTab current;
  final String? role;

  const AppBottomNav({super.key, required this.current, this.role});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final effectiveRole =
        role ?? ref.watch(authStateProvider).user?.role ?? 'client';
    final config = _configFor(context, ref, effectiveRole);
    final hasCenter = config.center != null;

    return Container(
      color: AppColors.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: SizedBox(
            height: 60,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(color: AppColors.border),
                      boxShadow: AppColors.navShadow,
                    ),
                    child: Row(
                      children: [
                        for (final spec in config.left)
                          Expanded(
                            child: _TabButton(
                              spec: spec,
                              active: spec.tab == current,
                              onTap: () => context.go(spec.route),
                            ),
                          ),
                        if (hasCenter) const Expanded(child: SizedBox.shrink()),
                        for (final spec in config.right)
                          Expanded(
                            child: _TabButton(
                              spec: spec,
                              active: spec.tab == current,
                              onTap: () => context.go(spec.route),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (config.center != null)
                  Positioned(
                    top: -16,
                    left: 0,
                    right: 0,
                    child: Center(child: _CenterButton(spec: config.center!)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  _NavConfig _configFor(BuildContext context, WidgetRef ref, String role) {
    const inicio = _TabSpec(
      tab: AppTab.inicio,
      route: '/',
      label: 'Inicio',
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
    );
    const perfil = _TabSpec(
      tab: AppTab.perfil,
      route: '/profile',
      label: 'Perfil',
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
    );

    switch (role) {
      case 'technician':
        return _NavConfig(
          left: [
            inicio,
            const _TabSpec(
              tab: AppTab.segunda,
              route: '/technician/available',
              label: 'Disponibles',
              icon: Icons.work_outline_rounded,
              activeIcon: Icons.work_rounded,
            ),
          ],
          right: [
            const _TabSpec(
              tab: AppTab.tercera,
              route: '/technician/requests',
              label: 'Mis servicios',
              icon: Icons.assignment_outlined,
              activeIcon: Icons.assignment_rounded,
            ),
            perfil,
          ],
          center: _CenterSpec(
            semanticsLabel: 'Actualizar ubicación o disponibilidad',
            icon: Icons.my_location_rounded,
            onTap: () => showTechnicianQuickSheet(context, ref),
          ),
        );
      case 'admin':
        return _NavConfig(
          left: [
            inicio,
            const _TabSpec(
              tab: AppTab.segunda,
              route: '/admin/users',
              label: 'Usuarios',
              icon: Icons.group_outlined,
              activeIcon: Icons.group_rounded,
            ),
          ],
          right: [
            const _TabSpec(
              tab: AppTab.tercera,
              route: '/admin/services',
              label: 'Servicios',
              icon: Icons.build_outlined,
              activeIcon: Icons.build_rounded,
            ),
            perfil,
          ],
          center: _CenterSpec(
            semanticsLabel: 'Gestionar tarifas',
            icon: Icons.local_offer_outlined,
            onTap: () => context.push('/admin/tariffs'),
          ),
        );
      case 'service_center':
        return const _NavConfig(left: [inicio, perfil]);
      case 'client':
      default:
        return _NavConfig(
          left: [
            inicio,
            const _TabSpec(
              tab: AppTab.segunda,
              route: '/vehicles',
              label: 'Motos',
              icon: Icons.two_wheeler_outlined,
              activeIcon: Icons.two_wheeler_rounded,
            ),
          ],
          right: [
            const _TabSpec(
              tab: AppTab.tercera,
              route: '/requests',
              label: 'Solicitudes',
              icon: Icons.receipt_long_outlined,
              activeIcon: Icons.receipt_long_rounded,
            ),
            perfil,
          ],
          center: _CenterSpec(
            semanticsLabel: 'Solicitar asistencia',
            icon: Icons.add_rounded,
            onTap: () => context.push('/request-service'),
          ),
        );
    }
  }
}

class _TabButton extends StatelessWidget {
  final _TabSpec spec;
  final bool active;
  final VoidCallback onTap;

  const _TabButton({
    required this.spec,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.primary : AppColors.inkMuted;
    return Semantics(
      container: true,
      button: true,
      selected: active,
      label: spec.label,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        key: Key('bottom_nav_${spec.tab.name}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: SizedBox(
          height: 60,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(active ? spec.activeIcon : spec.icon, size: 24, color: color),
              const SizedBox(height: 3),
              // Alto fijo + FittedBox: al 200 % el label se escala para caber en
              // la pestaña en vez de desbordar el Column (el nombre completo
              // sigue disponible en Semantics).
              SizedBox(
                height: 16,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      spec.label,
                      maxLines: 1,
                      style: AppTypography.labelSm.copyWith(
                        color: color,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                      ),
                    ),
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

class _CenterButton extends StatelessWidget {
  final _CenterSpec spec;

  const _CenterButton({required this.spec});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: spec.semanticsLabel,
      onTap: spec.onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: spec.semanticsLabel,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: const Key('bottom_nav_center'),
            onTap: spec.onTap,
            customBorder: const CircleBorder(),
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primary,
                border: Border.all(color: AppColors.surface, width: 4),
                boxShadow: AppColors.navShadow,
              ),
              child: Icon(spec.icon, color: Colors.white, size: 26),
            ),
          ),
        ),
      ),
    );
  }
}
