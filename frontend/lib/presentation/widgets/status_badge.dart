import 'package:flutter/material.dart';
import '../themes/app_theme.dart';

/// Badge de estado de una solicitud de servicio.
///
/// Accesibilidad: el texto de este badge va a 11-13 px, es decir **texto
/// normal** según WCAG 2.2 (por debajo de 18.66 px en negrita), por lo que cada
/// pareja color-de-texto / color-de-fondo debe cumplir 4.5:1. Los pares de abajo
/// están medidos; antes se generaba el fondo con `color.withOpacity(0.12)` sobre
/// el propio color, lo que dejaba 5 de 7 estados por debajo del umbral
/// (`pending` llegaba a 1.82:1).
class StatusBadge extends StatelessWidget {
  final String status;
  final bool small;

  const StatusBadge({super.key, required this.status, this.small = false});

  /// Color de texto e icono. Cumple >= 4.5:1 sobre [getBackgroundColor].
  static Color getColor(String status) {
    switch (status) {
      case 'pending':
        return AppColors.onWarningContainer; // #472A00 sobre #FFEEDE -> 11.59:1
      case 'assigned':
        return AppColors.onPrimaryContainer; // #00297A sobre #EFF0FF -> 11.62:1
      case 'on_way':
        return AppColors.purple; // sobre #F3E5F5 -> 7.06:1
      case 'on_site':
        return AppColors.teal; // sobre #E0F7FA -> 6.25:1
      case 'in_progress':
        return AppColors.rating; // #B45309 sobre #FFF3E0 -> 4.58:1
      case 'finished':
        return AppColors.onSuccessContainer; // #003914 sobre #C5FFC8 -> 11.60:1
      case 'cancelled':
        return AppColors.onDangerContainer; // #690005 sobre #FFEDEA -> 11.58:1
      default:
        return AppColors.onSurfaceContainer; // #191C1E sobre #E1E2E4 -> 13.21:1
    }
  }

  /// Fondo claro y fijo del badge. Usa los tokens `*Light` de [AppColors].
  static Color getBackgroundColor(String status) {
    switch (status) {
      case 'pending':
        return AppColors.warningContainer;
      case 'assigned':
        return AppColors.primaryContainer;
      case 'on_way':
        return AppColors.purpleLight;
      case 'on_site':
        return AppColors.tealLight;
      case 'in_progress':
        return AppColors.secondaryLight;
      case 'finished':
        return AppColors.successContainer;
      case 'cancelled':
        return AppColors.dangerContainer;
      default:
        return AppColors.surfaceContainer;
    }
  }

  static String getLabel(String status) {
    switch (status) {
      case 'pending':
        return 'Pendiente';
      case 'assigned':
        return 'Asignado';
      case 'on_way':
        return 'En camino';
      case 'on_site':
        return 'En sitio';
      case 'in_progress':
        return 'En proceso';
      case 'finished':
        return 'Finalizado';
      case 'cancelled':
        return 'Cancelado';
      default:
        return status;
    }
  }

  static IconData getIcon(String status) {
    switch (status) {
      case 'pending':
        return Icons.schedule_rounded;
      case 'assigned':
        return Icons.person_pin_rounded;
      case 'on_way':
        return Icons.directions_car_rounded;
      case 'on_site':
        return Icons.location_on_rounded;
      case 'in_progress':
        return Icons.build_rounded;
      case 'finished':
        return Icons.check_circle_rounded;
      case 'cancelled':
        return Icons.cancel_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = getColor(status);
    final background = getBackgroundColor(status);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: small ? 8 : 12,
        vertical: small ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      // Un solo nodo semántico: evita que el lector anuncie el icono suelto y
      // luego el texto por separado.
      child: MergeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(getIcon(status), size: small ? 14 : 16, color: color),
            const SizedBox(width: 4),
            Text(
              getLabel(status),
              style: TextStyle(
                color: color,
                fontSize: small ? 11 : 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
