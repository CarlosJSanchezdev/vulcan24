import 'package:flutter/material.dart';
import '../themes/app_theme.dart';
import 'ui.dart';

/// Cabecera de las pantallas del cliente (rediseño Stitch): avatar + saludo +
/// chip de vehículo + acciones a la derecha. El avatar abre Perfil.
class UiHeader extends StatelessWidget {
  final String name;
  final String? vehicleLabel;
  final Widget? trailing;
  final VoidCallback? onAvatarTap;

  const UiHeader({
    super.key,
    required this.name,
    this.vehicleLabel,
    this.trailing,
    this.onAvatarTap,
  });

  @override
  Widget build(BuildContext context) {
    final initial =
        name.trim().isEmpty ? 'U' : name.trim().substring(0, 1).toUpperCase();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: 'Ver perfil',
            excludeSemantics: true,
            child: InkWell(
              onTap: onAvatarTap,
              customBorder: const CircleBorder(),
              child: CircleAvatar(
                radius: 22,
                backgroundColor: AppColors.textPrimary,
                child: Text(
                  initial,
                  style: const TextStyle(
                    color: AppColors.onDark,
                    fontWeight: FontWeight.w700,
                    fontSize: 17,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Hola, $name', style: AppTypography.headlineMd.copyWith(color: AppColors.textPrimary)),
                if (vehicleLabel != null) ...[
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceContainer,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.two_wheeler_rounded,
                            size: 14, color: AppColors.onSurfaceContainer),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            vehicleLabel!,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelSm
                                .copyWith(color: AppColors.onSurfaceContainer),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Cabecera de las pantallas de administración (rediseño Stitch): avatar "A",
/// título "Administración", subtítulo y acciones de perfil/cerrar sesión.
class AdminTopHeader extends StatelessWidget {
  final VoidCallback? onProfile;
  final VoidCallback? onLogout;

  const AdminTopHeader({super.key, this.onProfile, this.onLogout});

  @override
  Widget build(BuildContext context) {
    return Padding(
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
                const SizedBox(height: 2),
                Text('Panel de control RoadAssist',
                    style: AppTypography.bodySm
                        .copyWith(color: AppColors.inkMuted)),
              ],
            ),
          ),
          if (onProfile != null)
            UiCircleIconButton(
              icon: Icons.person_outline_rounded,
              tooltip: 'Perfil',
              onPressed: onProfile!,
            ),
          if (onProfile != null && onLogout != null) const SizedBox(width: 8),
          if (onLogout != null)
            UiCircleIconButton(
              icon: Icons.logout_rounded,
              tooltip: 'Cerrar sesión',
              onPressed: onLogout!,
            ),
        ],
      ),
    );
  }
}
