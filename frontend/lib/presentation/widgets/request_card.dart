import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/models/service_request_model.dart';
import '../themes/app_theme.dart';
import 'status_badge.dart';

/// Tarjeta de solicitud reutilizable (pestaña Solicitudes y listas de cliente).
class RequestCard extends StatelessWidget {
  final ServiceRequest request;
  final VoidCallback? onTap;

  const RequestCard({super.key, required this.request, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.card,
      // Borde: sin él, blanco sobre surface (#F3F4F6) es 1.10:1 y la tarjeta
      // se percibe como si no existiera.
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        onTap: onTap ?? () => context.push('/request/${request.id}'),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: StatusBadge.getColor(request.status).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  StatusBadge.getIcon(request.status),
                  color: StatusBadge.getColor(request.status),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      request.service?.name ?? 'Servicio',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Solicitud #${request.id}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (request.technician != null &&
                        request.technician!.user?.name != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Técnico: ${request.technician!.user!.name}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              StatusBadge(status: request.status, small: true),
            ],
          ),
        ),
      ),
    );
  }
}
