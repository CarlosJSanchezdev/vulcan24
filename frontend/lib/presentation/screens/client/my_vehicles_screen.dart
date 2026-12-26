import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../data/models/vehicle_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/service_provider.dart';
import '../../themes/app_theme.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/ui.dart';
import '../../widgets/ui_header.dart';

/// "Mis motocicletas" (rediseño Stitch + F6): la moto principal va en tarjeta
/// oscura con cilindraje y tipo de llanta; las demás en tarjeta blanca.
class MyVehiclesScreen extends ConsumerStatefulWidget {
  const MyVehiclesScreen({super.key});

  @override
  ConsumerState<MyVehiclesScreen> createState() => _MyVehiclesScreenState();
}

class _MyVehiclesScreenState extends ConsumerState<MyVehiclesScreen> {
  final _formKey = GlobalKey<FormState>();
  final _brandController = TextEditingController();
  final _modelController = TextEditingController();
  final _yearController = TextEditingController();
  final _plateController = TextEditingController();
  final _engineCcController = TextEditingController();
  String _fuelType = 'gasoline';
  String _vehicleType = 'car';
  String _tireType = '';
  Vehicle? _editingVehicle;
  bool _saving = false;

  @override
  void dispose() {
    _brandController.dispose();
    _modelController.dispose();
    _yearController.dispose();
    _plateController.dispose();
    _engineCcController.dispose();
    super.dispose();
  }

  void _resetForm() {
    _brandController.clear();
    _modelController.clear();
    _yearController.clear();
    _plateController.clear();
    _engineCcController.clear();
    _fuelType = 'gasoline';
    _vehicleType = 'car';
    _tireType = '';
    _editingVehicle = null;
  }

  void _showAddEditDialog({Vehicle? vehicle}) {
    if (vehicle != null) {
      _editingVehicle = vehicle;
      _brandController.text = vehicle.brand;
      _modelController.text = vehicle.model;
      _yearController.text = vehicle.year.toString();
      _plateController.text = vehicle.plate;
      _engineCcController.text = vehicle.engineCc?.toString() ?? '';
      _fuelType = vehicle.fuelType;
      _vehicleType = vehicle.vehicleType;
      _tireType = vehicle.tireType ?? '';
    } else {
      _resetForm();
    }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
            left: 16,
            right: 16,
            top: 16,
          ),
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _editingVehicle != null
                        ? 'Editar motocicleta'
                        : 'Agregar motocicleta',
                    style: AppTypography.headlineMd
                        .copyWith(color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _brandController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Marca'),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Ingrese la marca del vehículo';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _modelController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Modelo'),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Ingrese el modelo del vehículo';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _yearController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Año'),
                    validator: (v) {
                      if (v == null || v.isEmpty) {
                        return 'Ingrese el año del vehículo';
                      }
                      final year = int.tryParse(v);
                      if (year == null) return 'El año debe ser un número';
                      if (year < 1900 || year > 2030) {
                        return 'El año debe estar entre 1900 y 2030';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _plateController,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Placa',
                      hintText: 'ABC-123',
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty) {
                        return 'Ingrese la placa del vehículo';
                      }
                      if (v.length < 5) return 'La placa es muy corta';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _engineCcController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Cilindraje (cc)',
                      hintText: '149',
                      suffixText: 'cc',
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty) return null; // opcional
                      final cc = int.tryParse(v);
                      if (cc == null) return 'El cilindraje debe ser un número';
                      if (cc < 49 || cc > 8000) {
                        return 'El cilindraje debe estar entre 49 y 8000 cc';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _tireType,
                    decoration: const InputDecoration(
                      labelText: 'Tipo de llanta',
                    ),
                    items: const [
                      DropdownMenuItem(value: '', child: Text('Sin especificar')),
                      DropdownMenuItem(
                          value: 'neumatico', child: Text('Con neumático')),
                      DropdownMenuItem(
                          value: 'sellomatic', child: Text('Sellomática')),
                      DropdownMenuItem(value: 'tubeless', child: Text('Tubeless')),
                      DropdownMenuItem(
                          value: 'camara', child: Text('Con cámara')),
                    ],
                    onChanged: (v) => setModalState(() => _tireType = v ?? ''),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _fuelType,
                    decoration: const InputDecoration(
                      labelText: 'Tipo de combustible',
                    ),
                    items: const [
                      DropdownMenuItem(value: 'gasoline', child: Text('Gasolina')),
                      DropdownMenuItem(value: 'electric', child: Text('Eléctrico')),
                      DropdownMenuItem(value: 'hybrid', child: Text('Híbrido')),
                    ],
                    onChanged: (v) => setModalState(() => _fuelType = v!),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _vehicleType,
                    decoration: const InputDecoration(
                      labelText: 'Tipo de vehículo',
                    ),
                    items: const [
                      DropdownMenuItem(value: 'motorcycle', child: Text('Motocicleta')),
                      DropdownMenuItem(value: 'car', child: Text('Automóvil')),
                    ],
                    onChanged: (v) => setModalState(() => _vehicleType = v!),
                  ),
                  const SizedBox(height: 20),
                  StatefulBuilder(
                    builder: (context, setSavingState) => UiPrimaryButton(
                      label: _editingVehicle != null ? 'Actualizar' : 'Guardar',
                      loading: _saving,
                      onPressed: () async {
                        if (!_formKey.currentState!.validate()) return;
                        final ok = await _saveVehicle();
                        if (ok && ctx.mounted) Navigator.pop(ctx);
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Vehicle _vehicleFromForm({int id = 0}) => Vehicle(
        id: id,
        brand: _brandController.text.trim(),
        model: _modelController.text.trim(),
        year: int.parse(_yearController.text.trim()),
        plate: _plateController.text.trim(),
        fuelType: _fuelType,
        vehicleType: _vehicleType,
        engineCc: int.tryParse(_engineCcController.text.trim()),
        tireType: _tireType.isEmpty ? null : _tireType,
      );

  Future<bool> _saveVehicle() async {
    setState(() => _saving = true);
    final repository = ref.read(vehicleRepositoryProvider);
    bool success = false;
    String? errorMessage;
    try {
      if (_editingVehicle != null) {
        await repository.updateVehicle(
            _editingVehicle!.id, _vehicleFromForm(id: _editingVehicle!.id));
      } else {
        await repository.createVehicle(_vehicleFromForm());
      }
      success = true;
    } catch (e) {
      errorMessage =
          e is ApiException ? e.message : 'No se pudo guardar la motocicleta';
    }
    if (mounted) {
      setState(() => _saving = false);
      ref.invalidate(vehiclesProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(success
              ? (_editingVehicle != null
                  ? 'Motocicleta actualizada'
                  : 'Motocicleta agregada')
              : errorMessage ?? 'Error al guardar'),
          backgroundColor: success ? AppColors.success : AppColors.danger,
        ),
      );
    }
    _resetForm();
    return success;
  }

  Future<void> _setPrimary(Vehicle vehicle) async {
    final error = await ref
        .read(authStateProvider.notifier)
        .updateProfile(primaryVehicleId: vehicle.id);
    if (!mounted) return;
    ref.invalidate(vehiclesProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error == null
            ? 'Moto principal actualizada'
            : 'No se pudo actualizar la moto principal'),
        backgroundColor: error == null ? AppColors.success : AppColors.danger,
      ),
    );
  }

  Future<void> _deleteVehicle(Vehicle vehicle) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar motocicleta'),
        content: Text('¿Está seguro de eliminar ${vehicle.displayName}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(
                foregroundColor: AppColors.onDangerContainer),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(vehicleRepositoryProvider).deleteVehicle(vehicle.id);
      if (!mounted) return;
      ref.invalidate(vehiclesProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Motocicleta eliminada'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is ApiException ? e.message : 'No se pudo eliminar la motocicleta',
          ),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final vehiclesAsync = ref.watch(vehiclesProvider);
    final user = ref.watch(authStateProvider).user;
    final name = user?.name.split(' ').first ?? 'Usuario';
    final vehicles = vehiclesAsync.valueOrNull ?? const <Vehicle>[];
    final primary = primaryVehicleOf(vehicles, user?.primaryVehicleId);

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(vehiclesProvider),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            UiHeader(
              name: name,
              vehicleLabel: primary == null
                  ? null
                  : '${primary.brand} ${primary.model} · ${primary.plate}',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  UiCircleIconButton(
                    icon: Icons.my_location_rounded,
                    tooltip: 'Mecánicos cerca',
                    onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Mecánicos certificados · 24/7'),
                        backgroundColor: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  UiCircleIconButton(
                    icon: Icons.notifications_outlined,
                    tooltip: 'Notificaciones',
                    onPressed: () => context.push('/requests'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Text('Mis motocicletas',
                  style: AppTypography.displayLg
                      .copyWith(color: AppColors.textPrimary)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Text(
                vehiclesAsync.maybeWhen(
                  data: (v) =>
                      '${v.length} ${v.length == 1 ? 'moto registrada' : 'motos registradas'} para asistencia inmediata',
                  orElse: () => 'Motos registradas para asistencia inmediata',
                ),
                style: AppTypography.bodySm.copyWith(color: AppColors.inkMuted),
              ),
            ),
            vehiclesAsync.when(
              data: (vehicles) {
                if (vehicles.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      children: [
                        const Icon(Icons.two_wheeler_outlined,
                            size: 80, color: AppColors.inkMuted),
                        const SizedBox(height: 16),
                        Text('No tienes motocicletas registradas',
                            textAlign: TextAlign.center,
                            style: AppTypography.headlineMd
                                .copyWith(color: AppColors.textPrimary)),
                        const SizedBox(height: 20),
                        OutlinedButton.icon(
                          onPressed: () => _showAddEditDialog(),
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Agregar motocicleta'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(52),
                            shape: const StadiumBorder(),
                            textStyle: AppTypography.labelLg,
                          ),
                        ),
                      ],
                    ),
                  );
                }
                return Column(
                  children: [
                    for (final v in vehicles)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: _VehicleCard(
                          vehicle: v,
                          isPrimary: v.id == primary?.id,
                          onRequest: () => context.push('/request-service'),
                          onEdit: () => _showAddEditDialog(vehicle: v),
                          onDelete: () => _deleteVehicle(v),
                          onMakePrimary: () => _setPrimary(v),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                      child: OutlinedButton.icon(
                        onPressed: () => _showAddEditDialog(),
                        icon: const Icon(Icons.add_circle_outline_rounded),
                        label: const Text('Agregar motocicleta'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                          shape: const StadiumBorder(),
                          side: const BorderSide(color: AppColors.border),
                          textStyle: AppTypography.labelLg,
                        ),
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
                      'No pudimos cargar tus vehículos',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      e is ApiException
                          ? e.message
                          : 'Verifica tu conexión e intenta de nuevo',
                      style: const TextStyle(color: AppColors.textSecondary),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    Center(
                      child: OutlinedButton.icon(
                        onPressed: () => ref.invalidate(vehiclesProvider),
                        icon: const Icon(Icons.refresh),
                        label: const Text('Reintentar'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const AppBottomNav(current: AppTab.segunda),
    );
  }
}

class _VehicleCard extends StatelessWidget {
  final Vehicle vehicle;
  final bool isPrimary;
  final VoidCallback onRequest;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onMakePrimary;

  const _VehicleCard({
    required this.vehicle,
    required this.isPrimary,
    required this.onRequest,
    required this.onEdit,
    required this.onDelete,
    required this.onMakePrimary,
  });

  @override
  Widget build(BuildContext context) {
    final isCar = vehicle.vehicleType == 'car';
    final fg = isPrimary ? AppColors.onDark : AppColors.textPrimary;
    final muted = isPrimary ? AppColors.onDarkMuted : AppColors.inkMuted;
    final statBg = isPrimary ? AppColors.darkCard : AppColors.surfaceContainer;
    final statLabel = isPrimary ? AppColors.onDarkMuted : AppColors.inkMuted;
    final statValue = isPrimary ? AppColors.onDark : AppColors.textPrimary;

    final ccLabel =
        vehicle.engineCc != null ? '${vehicle.engineCc} cc' : 'Sin dato';
    final tireLabel = vehicle.tireTypeLabel ?? 'Sin dato';

    Widget statTile(Widget child) => Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: statBg,
            borderRadius: BorderRadius.circular(AppRadius.tile),
          ),
          child: child,
        );

    Widget stat(String label, String value) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: AppTypography.labelSm.copyWith(color: statLabel)),
            const SizedBox(height: 2),
            Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.titleMd.copyWith(color: statValue)),
          ],
        );

    Widget menu({required Color iconColor, Color? background}) {
      return PopupMenuButton<String>(
        tooltip: 'Opciones de ${vehicle.displayName}',
        icon: Icon(Icons.more_vert_rounded, color: iconColor, size: 20),
        onSelected: (v) {
          if (v == 'primary') {
            onMakePrimary();
          } else if (v == 'edit') {
            onEdit();
          } else if (v == 'delete') {
            onDelete();
          }
        },
        itemBuilder: (context) => [
          if (!isPrimary)
            const PopupMenuItem(value: 'primary', child: Text('Hacer principal')),
          const PopupMenuItem(value: 'edit', child: Text('Editar')),
          const PopupMenuItem(value: 'delete', child: Text('Eliminar')),
        ],
      );
    }

    final topRow = Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: isPrimary
                ? AppColors.primary
                : AppColors.primaryContainer,
            borderRadius: BorderRadius.circular(AppRadius.tile),
          ),
          child: Icon(
            isCar ? Icons.directions_car_rounded : Icons.two_wheeler_rounded,
            color: isPrimary ? AppColors.onDark : AppColors.onPrimaryContainer,
            size: 24,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(vehicle.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.titleMd.copyWith(color: fg)),
              const SizedBox(height: 2),
              Text(
                'Placa: ${vehicle.plate} · ${vehicle.fuelLabel}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodySm.copyWith(color: muted),
              ),
            ],
          ),
        ),
        if (isPrimary) ...[
          const SizedBox(width: 8),
          const UiBadge(
            label: 'Principal',
            background: AppColors.onDark,
            foreground: AppColors.textPrimary,
          ),
        ] else
          menu(iconColor: AppColors.inkMuted),
      ],
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isPrimary ? AppColors.textPrimary : AppColors.card,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: isPrimary ? null : Border.all(color: AppColors.border),
        boxShadow: isPrimary ? AppColors.navShadow : AppColors.softShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          topRow,
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: statTile(stat('Cilindraje', ccLabel))),
              const SizedBox(width: 10),
              Expanded(child: statTile(stat('Tipo de llanta', tireLabel))),
            ],
          ),
          if (isPrimary) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: UiPrimaryButton(
                    label: 'Pedir asistencia',
                    onPressed: onRequest,
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(
                    color: AppColors.darkCardElevated,
                    shape: BoxShape.circle,
                  ),
                  child: menu(iconColor: AppColors.onDark),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
