import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../providers/service_provider.dart';
import '../../themes/app_theme.dart';
import '../../widgets/camera_capture_screen.dart';
import '../../widgets/contact_actions.dart';
import '../../widgets/evidence_gallery.dart';
import '../../widgets/status_badge.dart';
import '../../../data/models/service_request_model.dart';
import '../../../core/network/api_exception.dart';

class TechnicianRequestDetailScreen extends ConsumerStatefulWidget {
  final int requestId;

  const TechnicianRequestDetailScreen({super.key, required this.requestId});

  @override
  ConsumerState<TechnicianRequestDetailScreen> createState() =>
      _TechnicianRequestDetailScreenState();
}

class _TechnicianRequestDetailScreenState
    extends ConsumerState<TechnicianRequestDetailScreen> {
  String? _loadingStatus;
  String? _loadingEvidence;

  @override
  void initState() {
    super.initState();
    // El listado no trae `evidences` (son base64); se pide el detalle al abrir
    // para poder mostrar las fotos ya subidas.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(serviceRequestsProvider.notifier).refreshRequest(widget.requestId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final requestAsync = ref.watch(serviceRequestsProvider.select((state) {
      return state.whenData((list) {
        for (final r in list) {
          if (r.id == widget.requestId) return r;
        }
        return null;
      });
    }));

    return Scaffold(
      appBar: AppBar(
        title: Text('Solicitud #${widget.requestId}'),
      ),
      body: requestAsync.when(
        data: (request) {
          if (request == null) {
            return const Center(child: Text('Solicitud no encontrada'));
          }
          return _TechnicianRequestContent(
            request: request,
            loadingStatus: _loadingStatus,
            loadingEvidence: _loadingEvidence,
            onUpdateStatus: _updateStatus,
            onUploadEvidence: _uploadEvidence,
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, s) => Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.cloud_off_rounded, size: 48, color: AppColors.textSecondary),
              const SizedBox(height: 8),
              const Text(
                'No pudimos cargar la solicitud',
                style: TextStyle(fontWeight: FontWeight.w600),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                e is ApiException ? e.message : 'Verifica tu conexión',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _updateStatus(ServiceRequest request, String newStatus) async {
    setState(() => _loadingStatus = newStatus);
    final success = await ref
        .read(serviceRequestsProvider.notifier)
        .updateStatus(request.id, newStatus);
    if (mounted) {
      setState(() => _loadingStatus = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? 'Estado actualizado: ${_statusLabel(newStatus)}'
                : 'Error al actualizar estado',
          ),
          backgroundColor: success ? AppColors.success : AppColors.danger,
        ),
      );
    }
  }

  /// Sube el registro fotográfico (antes/después) del servicio.
  /// Pide la fuente (cámara real del equipo o galería), obtiene los bytes y sube
  /// la evidencia. Cualquier fallo se muestra al usuario (antes se silenciaba).
  Future<void> _uploadEvidence(ServiceRequest request, String type) async {
    final source = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Tomar foto'),
              subtitle: const Text('Usa la cámara del equipo'),
              onTap: () => Navigator.pop(ctx, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Elegir de galería'),
              subtitle: const Text('Selecciona una imagen del equipo'),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    Uint8List? bytes;
    try {
      if (source == 'camera') {
        // getMedia/getUserMedia: abre la webcam real en web y la cámara en móvil.
        bytes = await Navigator.of(context).push<Uint8List>(
          MaterialPageRoute(builder: (_) => const CameraCaptureScreen()),
        );
      } else {
        final image = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: 1280,
          maxHeight: 1280,
          imageQuality: 70,
        );
        if (image != null) bytes = await image.readAsBytes();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudo obtener la imagen: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
      return;
    }
    if (bytes == null || bytes.isEmpty || !mounted) return;

    setState(() => _loadingEvidence = type);
    // Para este entorno local no hay servidor de archivos: la imagen viaja
    // codificada en base64 y el backend la guarda en evidences.file_path.
    final dataUrl = 'data:image/jpeg;base64,${base64Encode(bytes)}';
    final ok = await ref
        .read(serviceRequestsProvider.notifier)
        .uploadEvidence(request.id, type, dataUrl);

    if (mounted) {
      setState(() => _loadingEvidence = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ok
              ? 'Evidencia "${type == 'before' ? 'antes' : 'después'}" guardada'
              : 'No se pudo guardar la evidencia'),
          backgroundColor: ok ? AppColors.success : AppColors.danger,
        ),
      );
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'on_way':
        return 'En camino';
      case 'on_site':
        return 'En sitio';
      case 'in_progress':
        return 'En proceso';
      case 'finished':
        return 'Finalizado';
      default:
        return status;
    }
  }
}

class _TechnicianRequestContent extends StatelessWidget {
  final ServiceRequest request;
  final String? loadingStatus;
  final String? loadingEvidence;
  final Future<void> Function(ServiceRequest, String) onUpdateStatus;
  final Future<void> Function(ServiceRequest, String) onUploadEvidence;

  const _TechnicianRequestContent({
    required this.request,
    required this.loadingStatus,
    required this.loadingEvidence,
    required this.onUpdateStatus,
    required this.onUploadEvidence,
  });

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(symbol: '\$');

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        request.service?.name ?? 'Servicio',
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                      _buildStatusChip(request.status),
                    ],
                  ),
                  if (request.service?.description != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      request.service!.description!,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  ],
                  const Divider(height: 24),
                  _InfoRow(
                    icon: Icons.person,
                    label: 'Cliente',
                    value: request.user?.name ?? '-',
                  ),
                  const SizedBox(height: 8),
                  _InfoRow(
                    icon: Icons.phone,
                    label: 'Teléfono',
                    value: request.user?.phone ?? '-',
                    // Llamar / SMS / WhatsApp, en la misma fila del teléfono.
                    trailing: ContactActions(
                      phone: request.user?.phone,
                      name: request.user?.name ?? 'el cliente',
                    ),
                  ),
                  const SizedBox(height: 8),
                  _InfoRow(
                    icon: Icons.directions_car,
                    label: 'Vehículo',
                    value: request.vehicle?.displayName ?? '-',
                  ),
                  const SizedBox(height: 8),
                  _InfoRow(
                    icon: Icons.location_on,
                    label: 'Ubicación',
                    value:
                        '${request.latitude.toStringAsFixed(4)}, ${request.longitude.toStringAsFixed(4)}',
                  ),
                  if (request.notes != null && request.notes!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _InfoRow(
                      icon: Icons.notes,
                      label: 'Notas',
                      value: request.notes!,
                    ),
                  ],
                  if (request.totalPrice != null) ...[
                    const SizedBox(height: 8),
                    _InfoRow(
                      icon: Icons.attach_money,
                      label: 'Precio',
                      value: currencyFormat.format(request.totalPrice),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Actualizar Estado',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          _buildStatusButtons(context, request.status),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Evidencias del servicio',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: loadingEvidence == 'before'
                              ? null
                              : () => onUploadEvidence(request, 'before'),
                          icon: loadingEvidence == 'before'
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.camera_alt),
                          label: const Text('Antes'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: loadingEvidence == 'after'
                              ? null
                              : () => onUploadEvidence(request, 'after'),
                          icon: loadingEvidence == 'after'
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.camera_alt),
                          label: const Text('Después'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (request.evidences.isNotEmpty) ...[
            const SizedBox(height: 16),
            EvidenceGallery(evidences: request.evidences),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusChip(String status) {
    // Delegado en StatusBadge: ver request_detail_screen.dart. La versión
    // anterior duplicaba el mapeo con colores de Material inaccesibles.
    return StatusBadge(status: status);
  }

  Widget _buildStatusButtons(BuildContext context, String currentStatus) {
    final buttons = <Widget>[];

    if (currentStatus == 'assigned') {
      buttons.add(
        _StatusButton(
          icon: Icons.directions_car,
          label: 'Iniciar camino',
          // Blanco encima: AppColors.purple 7.06:1 (AppColors.purple daba 4.16:1).
          color: AppColors.purple,
          isLoading: loadingStatus == 'on_way',
          onPressed: () => onUpdateStatus(request, 'on_way'),
        ),
      );
      buttons.add(const SizedBox(height: 12));
    }

    if (currentStatus == 'on_way') {
      buttons.add(
        _StatusButton(
          icon: Icons.location_on,
          label: 'Llegué al sitio',
          // Blanco encima: AppColors.teal 6.46:1 (AppColors.teal daba 3.00:1).
          color: AppColors.teal,
          isLoading: loadingStatus == 'on_site',
          onPressed: () => onUpdateStatus(request, 'on_site'),
        ),
      );
      buttons.add(const SizedBox(height: 12));
    }

    if (currentStatus == 'on_site') {
      buttons.add(
        _StatusButton(
          icon: Icons.build,
          label: 'Iniciar trabajo',
          // Blanco encima: AppColors.warning 4.92:1 (AppColors.warning daba 1.63:1).
          color: AppColors.warning,
          isLoading: loadingStatus == 'in_progress',
          onPressed: () => onUpdateStatus(request, 'in_progress'),
        ),
      );
      buttons.add(const SizedBox(height: 12));
    }

    if (currentStatus == 'in_progress') {
      buttons.add(
        _StatusButton(
          icon: Icons.check_circle,
          label: 'Finalizar servicio',
          // Blanco encima: AppColors.success 5.13:1 (AppColors.success daba 2.78:1).
          color: AppColors.success,
          isLoading: loadingStatus == 'finished',
          onPressed: () => onUpdateStatus(request, 'finished'),
        ),
      );
      buttons.add(const SizedBox(height: 12));
    }

    if (buttons.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: Text(
              'Esta solicitud está $currentStatus',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ),
        ),
      );
    }

    return Column(children: buttons);
  }
}

class _StatusButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool isLoading;
  final Future<void> Function() onPressed;

  const _StatusButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.isLoading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton.icon(
        onPressed: isLoading ? null : () => onPressed(),
        icon: isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Icon(icon),
        label: Text(label),
        style: ElevatedButton.styleFrom(backgroundColor: color),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  /// Acciones que pertenecen a este dato (p. ej. llamar/SMS al cliente).
  /// Van en la misma fila, alineadas a la derecha, para no romper la lectura.
  final Widget? trailing;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(icon, size: 20, color: AppColors.textSecondary),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              Text(value),
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}
