import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/format.dart';
import '../../../data/models/service_model.dart';
import '../../../data/models/vehicle_model.dart';
import '../../providers/service_provider.dart';
import '../../themes/app_theme.dart';
import '../../widgets/location_picker.dart';
import '../../widgets/service_icon.dart';
import '../../widgets/ui.dart';

/// Rediseño Stitch: Solicitar asistencia (pasos 1/2/3 + total fijo).
class RequestServiceScreen extends ConsumerStatefulWidget {
  const RequestServiceScreen({super.key});

  @override
  ConsumerState<RequestServiceScreen> createState() =>
      _RequestServiceScreenState();
}

class _RequestServiceScreenState extends ConsumerState<RequestServiceScreen> {
  int? _selectedVehicleId;
  int? _selectedServiceId;
  final _notesController = TextEditingController();
  double? _latitude;
  double? _longitude;
  bool _showMap = false;
  bool _isLoadingLocation = false;
  bool _submitting = false;

  String? _vehicleError;
  String? _serviceError;
  String? _locationError;
  String? _submitError;

  final _locationSectionKey = GlobalKey();
  final _vehicleSectionKey = GlobalKey();
  final _serviceSectionKey = GlobalKey();
  final _submitErrorKey = GlobalKey();

  static const _fuelLabels = {
    'gasoline': 'Gasolina',
    'electric': 'Eléctrico',
    'hybrid': 'Híbrido',
  };

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _getCurrentLocation() async {
    setState(() => _isLoadingLocation = true);
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
        _locationError = null;
      });
    } catch (e) {
      setState(() {
        _latitude ??= 4.7110;
        _longitude ??= -74.0721;
      });
    }
    setState(() => _isLoadingLocation = false);
  }

  void _onLocationSelected(double lat, double lng) {
    setState(() {
      _latitude = lat;
      _longitude = lng;
      _locationError = null;
      _showMap = false;
    });
  }

  Future<void> _submitRequest() async {
    final vehicleError =
        _selectedVehicleId == null ? 'Seleccione una motocicleta' : null;
    final serviceError = _selectedServiceId == null
        ? 'Seleccione el tipo de servicio que necesita'
        : null;
    final locationError = (_latitude == null || _longitude == null)
        ? 'Seleccione una ubicación en el mapa o pulse "Actualizar"'
        : null;

    if (vehicleError != null || serviceError != null || locationError != null) {
      setState(() {
        _vehicleError = vehicleError;
        _serviceError = serviceError;
        _locationError = locationError;
        _submitError = null;
      });

      final firstErrorKey = locationError != null
          ? _locationSectionKey
          : vehicleError != null
              ? _vehicleSectionKey
              : _serviceSectionKey;
      final ctx = firstErrorKey.currentContext;
      if (ctx != null) {
        await Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 300),
          alignment: 0.1,
        );
      }
      return;
    }

    setState(() {
      _submitting = true;
      _submitError = null;
    });
    try {
      final request = await ref.read(serviceRequestsProvider.notifier).createRequest(
        vehicleId: _selectedVehicleId!,
        serviceId: _selectedServiceId!,
        latitude: _latitude!,
        longitude: _longitude!,
        notes: _notesController.text.isNotEmpty ? _notesController.text : null,
      );

      if (request != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Solicitud creada exitosamente'),
            backgroundColor: AppColors.success,
          ),
        );
        context.go('/request/${request.id}');
      } else if (mounted) {
        setState(() => _submitError = 'No se pudo crear la solicitud. Intente nuevamente.');
        _scrollToSubmitError();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _submitError =
            e is ApiException ? e.message : 'Error de conexión. Verifique su internet.');
        _scrollToSubmitError();
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _scrollToSubmitError() async {
    final ctx = _submitErrorKey.currentContext;
    if (ctx != null) {
      await Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 300),
        alignment: 0.9,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final vehiclesAsync = ref.watch(vehiclesProvider);
    final servicesAsync = ref.watch(servicesProvider);

    final selectedService = servicesAsync.maybeWhen(
      data: (services) => services
          .where((s) => s.id == _selectedServiceId)
          .firstOrNull,
      orElse: () => null,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Solicitar asistencia'),
        actions: [
          TextButton.icon(
            onPressed: () => setState(() => _showMap = !_showMap),
            icon: Icon(_showMap ? Icons.list_rounded : Icons.map_outlined),
            label: Text(_showMap ? 'Lista' : 'Ver mapa'),
          ),
        ],
      ),
      body: _showMap
          ? LocationPicker(
              initialLatitude: _latitude,
              initialLongitude: _longitude,
              onLocationSelected: _onLocationSelected,
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                // ---- Ubicación (tarjeta oscura, diseño Stitch) ----
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.textPrimary,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    boxShadow: AppColors.navShadow,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _isLoadingLocation
                              ? Icons.location_searching
                              : _latitude != null
                                  ? Icons.my_location_rounded
                                  : Icons.location_off_rounded,
                          color: AppColors.onDark,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Punto de asistencia GPS',
                                style: AppTypography.labelSm
                                    .copyWith(color: AppColors.onDarkMuted)),
                            const SizedBox(height: 2),
                            Text(
                              _isLoadingLocation
                                  ? 'Obteniendo ubicación…'
                                  : _latitude != null
                                      ? '${_latitude!.toStringAsFixed(4)}, ${_longitude!.toStringAsFixed(4)}'
                                      : 'Sin ubicación',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.titleMd
                                  .copyWith(color: AppColors.onDark),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Semantics(
                        button: true,
                        label: 'Actualizar ubicación GPS',
                        child: InkWell(
                          onTap: _getCurrentLocation,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          child: const Padding(
                            padding: EdgeInsets.all(8),
                            child: Icon(Icons.refresh_rounded,
                                color: AppColors.onDarkMuted, size: 20),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Semantics(
                        button: true,
                        label: 'Editar ubicación en el mapa',
                        child: Material(
                          color: AppColors.darkCardElevated,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          child: InkWell(
                            onTap: () => setState(() => _showMap = true),
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 8),
                              child: Text('Editar',
                                  style: AppTypography.labelSm.copyWith(
                                      color: AppColors.onDark,
                                      fontWeight: FontWeight.w600)),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_locationError != null)
                  _FieldError(key: _locationSectionKey, message: _locationError!),

                const SizedBox(height: 24),
                const _StepTitle(n: '1', title: 'Tu motocicleta'),
                const SizedBox(height: 12),
                vehiclesAsync.when(
                  data: (vehicles) {
                    if (vehicles.isEmpty) {
                      return UiCard(
                        child: Column(
                          children: [
                            const Text('No tienes motocicletas registradas', style: AppTypography.bodyMd),
                            const SizedBox(height: 8),
                            UiPrimaryButton(
                              label: 'Agregar motocicleta',
                              icon: Icons.add_rounded,
                              expanded: false,
                              onPressed: () => context.push('/vehicles'),
                            ),
                          ],
                        ),
                      );
                    }
                    return Column(
                      children: [
                        for (final v in vehicles)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _SelectCard(
                              selected: _selectedVehicleId == v.id,
                              onTap: () => setState(() {
                                _selectedVehicleId = v.id;
                                _vehicleError = null;
                              }),
                              child: _VehicleRow(vehicle: v),
                            ),
                          ),
                      ],
                    );
                  },
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (e, s) => _inlineError('No se pudieron cargar tus motocicletas'),
                ),
                if (_vehicleError != null)
                  _FieldError(key: _vehicleSectionKey, message: _vehicleError!),

                const SizedBox(height: 24),
                const _StepTitle(n: '2', title: '¿Qué le pasó a tu moto?'),
                const SizedBox(height: 12),
                servicesAsync.when(
                  data: (services) => Column(
                    children: [
                      for (final s in services)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _SelectCard(
                            selected: _selectedServiceId == s.id,
                            onTap: () => setState(() {
                              _selectedServiceId = s.id;
                              _serviceError = null;
                            }),
                            child: _ServiceRow(
                              service: s,
                              selected: _selectedServiceId == s.id,
                            ),
                          ),
                        ),
                    ],
                  ),
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (e, s) => _inlineError('No se pudieron cargar los servicios'),
                ),
                if (_serviceError != null)
                  _FieldError(key: _serviceSectionKey, message: _serviceError!),

                const SizedBox(height: 24),
                const _StepTitle(n: '3', title: 'Detalles adicionales (opcional)'),
                const SizedBox(height: 12),
                TextField(
                  controller: _notesController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText: 'Describa el problema o punto de referencia…',
                  ),
                ),
                if (_submitError != null) ...[
                  _FieldError(key: _submitErrorKey, message: _submitError!),
                  const SizedBox(height: 12),
                ],
              ],
            ),
      bottomNavigationBar: _showMap
          ? null
          : Container(
              color: AppColors.card,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Total estimado',
                              style: AppTypography.labelSm
                                  .copyWith(color: AppColors.inkMuted)),
                          const SizedBox(height: 2),
                          Text(
                            selectedService != null
                                ? formatCop(selectedService.basePrice)
                                : '—',
                            style: AppTypography.headlineMd
                                .copyWith(color: AppColors.textPrimary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    UiPrimaryButton(
                      label: 'Confirmar asistencia',
                      expanded: false,
                      loading: _submitting,
                      onPressed: _submitRequest,
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _inlineError(String msg) {
    return UiCard(
      child: Row(
        children: [
          const Icon(Icons.cloud_off_rounded, color: AppColors.inkMuted, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Text(msg,
                style: AppTypography.bodySm.copyWith(color: AppColors.inkMuted)),
          ),
        ],
      ),
    );
  }
}

class _StepTitle extends StatelessWidget {
  final String n;
  final String title;

  const _StepTitle({required this.n, required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: const BoxDecoration(
            color: AppColors.textPrimary,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(n,
              style: const TextStyle(
                  color: AppColors.onDark, fontWeight: FontWeight.w700, fontSize: 13)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(title,
              style: AppTypography.headlineMd
                  .copyWith(color: AppColors.textPrimary)),
        ),
      ],
    );
  }
}

/// Tarjeta seleccionable (radio) con borde primario + check cuando está activa.
class _SelectCard extends StatelessWidget {
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  const _SelectCard({
    required this.selected,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppColors.primaryContainer.withOpacity(0.2)
          : AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(
          color: selected ? AppColors.primary : AppColors.border,
          width: selected ? 2 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Expanded(child: child),
              const SizedBox(width: 8),
              Icon(
                selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                color: selected ? AppColors.primary : AppColors.inkMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VehicleRow extends StatelessWidget {
  final Vehicle vehicle;

  const _VehicleRow({required this.vehicle});

  @override
  Widget build(BuildContext context) {
    final fuel =
        _RequestServiceScreenState._fuelLabels[vehicle.fuelType] ?? vehicle.fuelType;
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.surfaceContainer,
            borderRadius: BorderRadius.circular(AppRadius.tile),
          ),
          child: const Icon(Icons.two_wheeler_rounded,
              color: AppColors.onSurfaceContainer, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(vehicle.displayName, style: AppTypography.titleMd),
              const SizedBox(height: 2),
              Text('Placa: ${vehicle.plate} · $fuel',
                  style: AppTypography.bodySm
                      .copyWith(color: AppColors.inkMuted)),
            ],
          ),
        ),
      ],
    );
  }
}

class _ServiceRow extends StatelessWidget {
  final Service service;
  final bool selected;

  const _ServiceRow({required this.service, required this.selected});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.textPrimary,
            borderRadius: BorderRadius.circular(AppRadius.tile),
          ),
          child: Icon(serviceIcon(service.name),
              color: AppColors.primary, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(service.name, style: AppTypography.titleMd),
              const SizedBox(height: 2),
              Text('${service.durationMinutes} min · ${service.description ?? ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySm
                      .copyWith(color: AppColors.inkMuted)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(formatCop(service.basePrice),
            style: AppTypography.labelLg.copyWith(
                color: selected ? AppColors.primary : AppColors.textPrimary)),
      ],
    );
  }
}

/// Error de validación inline de una sección (persistente + liveRegion).
class _FieldError extends StatelessWidget {
  final String message;

  const _FieldError({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      container: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.error_outline_rounded, size: 18, color: AppColors.danger),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(color: AppColors.danger, fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
