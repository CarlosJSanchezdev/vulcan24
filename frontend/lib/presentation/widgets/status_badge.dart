import 'package:flutter/material.dart';
import '../themes/app_theme.dart';

class StatusBadge extends StatelessWidget {
  final String status;
  final bool small;

  const StatusBadge({super.key, required this.status, this.small = false});

  static Color getColor(String status) {
    switch (status) {
      case 'pending':
        return AppColors.warning;
      case 'assigned':
        return AppColors.primary;
      case 'on_way':
        return const Color(0xFF7B1FA2);
      case 'on_site':
        return const Color(0xFF00838F);
      case 'in_progress':
        return AppColors.secondary;
      case 'finished':
        return AppColors.success;
      case 'cancelled':
        return AppColors.danger;
      default:
        return AppColors.textSecondary;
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
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: small ? 8 : 12,
        vertical: small ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
      ),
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
    );
  }
}
