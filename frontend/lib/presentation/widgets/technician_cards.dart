import 'package:flutter/material.dart';

import '../../core/utils/format.dart';

import '../../data/models/service_request_model.dart';
import '../themes/app_theme.dart';
import 'status_badge.dart';
import 'service_icon.dart';
import 'ui.dart';

/// Tarjeta de solicitud disponible para que un técnico la acepte (rediseño
/// Stitch): categoría + nombre del servicio, precio, vehículo, ubicación y
/// botón "Aceptar servicio" a ancho completo.
class TechnicianAvailableRequestCard extends StatelessWidget {
  final ServiceRequest request;
  final bool isAccepting;
  final VoidCallback onAccept;

  /// La primera tarjeta va con botón azul (destacada); el resto en ink, como en
  /// el diseño de "Solicitudes disponibles".
  final bool highlighted;

  const TechnicianAvailableRequestCard({
    super.key,
    required this.request,
    required this.isAccepting,
    required this.onAccept,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    final category = serviceShortName(request.service?.name);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.border),
          boxShadow: AppColors.softShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 64,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      category,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelSm
                          .copyWith(color: AppColors.inkMuted),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        request.service?.name ?? 'Servicio',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.titleMd
                            .copyWith(color: AppColors.textPrimary),
                      ),
                      if (request.vehicle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          '${request.vehicle!.brand} ${request.vehicle!.model} · ${request.vehicle!.plate}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySm
                              .copyWith(color: AppColors.inkMuted),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  formatCop(
                      request.totalPrice ?? request.service?.basePrice ?? 0),
                  style: AppTypography.labelLg
                      .copyWith(color: AppColors.textPrimary),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.location_on_outlined,
                    size: 16, color: AppColors.inkMuted),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    '${request.latitude.toStringAsFixed(4)}, ${request.longitude.toStringAsFixed(4)} · ${request.user?.name ?? 'Cliente'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySm
                        .copyWith(color: AppColors.inkMuted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            UiPrimaryButton(
              label: 'Aceptar servicio',
              loading: isAccepting,
              height: 44,
              background:
                  highlighted ? AppColors.primary : AppColors.textPrimary,
              onPressed: isAccepting ? null : onAccept,
            ),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta de una solicitud asignada al técnico (sección/pestaña
/// "Mis solicitudes").
class TechnicianMyRequestCard extends StatelessWidget {
  final ServiceRequest request;
  final VoidCallback onTap;

  const TechnicianMyRequestCard({
    super.key,
    required this.request,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: const BorderSide(color: AppColors.border),
        ),
        child: InkWell(
          onTap: onTap,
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
                        request.user?.name ?? 'Cliente',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                StatusBadge(status: request.status, small: true),
                const SizedBox(width: 4),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
