import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/auth_provider.dart';
import '../../../data/models/vehicle_model.dart';
import '../../../core/network/api_exception.dart';

final vehiclesProvider = FutureProvider<List<Vehicle>>((ref) async {
  final repository = ref.read(vehicleRepositoryProvider);
  return repository.getVehicles();
});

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
  String _fuelType = 'gasoline';
  String _vehicleType = 'car';
  Vehicle? _editingVehicle;

  @override
  void dispose() {
    _brandController.dispose();
    _modelController.dispose();
    _yearController.dispose();
    _plateController.dispose();
    super.dispose();
  }

  void _resetForm() {
    _brandController.clear();
    _modelController.clear();
    _yearController.clear();
    _plateController.clear();
    _fuelType = 'gasoline';
    _vehicleType = 'car';
    _editingVehicle = null;
  }

  void _showAddEditDialog({Vehicle? vehicle}) {
    if (vehicle != null) {
      _editingVehicle = vehicle;
      _brandController.text = vehicle.brand;
      _modelController.text = vehicle.model;
      _yearController.text = vehicle.year.toString();
      _plateController.text = vehicle.plate;
      _fuelType = vehicle.fuelType;
      _vehicleType = vehicle.vehicleType;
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
                    _editingVehicle != null ? 'Editar Vehículo' : 'Agregar Vehículo',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _brandController,
                    decoration: const InputDecoration(
                      labelText: 'Marca',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Ingrese la marca del vehículo';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _modelController,
                    decoration: const InputDecoration(
                      labelText: 'Modelo',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Ingrese el modelo del vehículo';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _yearController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Año',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Ingrese el año del vehículo';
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
                    decoration: const InputDecoration(
                      labelText: 'Placa',
                      hintText: 'ABC-123',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Ingrese la placa del vehículo';
                      if (v.length < 5) return 'La placa es muy corta';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _fuelType,
                    decoration: const InputDecoration(
                      labelText: 'Tipo de combustible',
                      border: OutlineInputBorder(),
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
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'car', child: Text('Automóvil')),
                      DropdownMenuItem(value: 'motorcycle', child: Text('Motocicleta')),
                    ],
                    onChanged: (v) => setModalState(() => _vehicleType = v!),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () async {
                      if (_formKey.currentState!.validate()) {
                        Navigator.pop(ctx);
                        _saveVehicle();
                      }
                    },
                    child: Text(_editingVehicle != null ? 'Actualizar' : 'Guardar'),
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

  Future<void> _saveVehicle() async {
    final repository = ref.read(vehicleRepositoryProvider);
    bool success = false;

    if (_editingVehicle != null) {
      final vehicle = Vehicle(
        id: _editingVehicle!.id,
        brand: _brandController.text,
        model: _modelController.text,
        year: int.parse(_yearController.text),
        plate: _plateController.text,
        fuelType: _fuelType,
        vehicleType: _vehicleType,
      );
      await repository.updateVehicle(_editingVehicle!.id, vehicle);
      success = true;
    } else {
      final vehicle = Vehicle(
        id: 0,
        brand: _brandController.text,
        model: _modelController.text,
        year: int.parse(_yearController.text),
        plate: _plateController.text,
        fuelType: _fuelType,
        vehicleType: _vehicleType,
      );
      await repository.createVehicle(vehicle);
      success = true;
    }

    if (mounted) {
      ref.invalidate(vehiclesProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(success
              ? (_editingVehicle != null ? 'Vehículo actualizado' : 'Vehículo agregado')
              : 'Error al guardar'),
          backgroundColor: success ? Colors.green : Colors.red,
        ),
      );
    }
    _resetForm();
  }

  Future<void> _deleteVehicle(Vehicle vehicle) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar Vehículo'),
        content: Text('¿Está seguro de eliminar ${vehicle.displayName}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final repository = ref.read(vehicleRepositoryProvider);
      try {
        await repository.deleteVehicle(vehicle.id);
        if (mounted) {
          ref.invalidate(vehiclesProvider);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Vehículo eliminado'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Error al eliminar'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  String _getFuelTypeLabel(String fuelType) {
    switch (fuelType) {
      case 'gasoline': return 'Gasolina';
      case 'electric': return 'Eléctrico';
      case 'hybrid': return 'Híbrido';
      default: return fuelType;
    }
  }

  String _getVehicleTypeLabel(String vehicleType) {
    switch (vehicleType) {
      case 'car': return 'Automóvil';
      case 'motorcycle': return 'Motocicleta';
      default: return vehicleType;
    }
  }

  @override
  Widget build(BuildContext context) {
    final vehiclesAsync = ref.watch(vehiclesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis Vehículos'),
      ),
      body: vehiclesAsync.when(
        data: (vehicles) {
          if (vehicles.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.directions_car_outlined, size: 80, color: Colors.grey),
                  const SizedBox(height: 16),
                  const Text(
                    'No tiene vehículos registrados',
                    style: TextStyle(fontSize: 18, color: Colors.grey),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: () => _showAddEditDialog(),
                    icon: const Icon(Icons.add),
                    label: const Text('Agregar vehículo'),
                  ),
                ],
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: vehicles.length,
            itemBuilder: (context, index) {
              final vehicle = vehicles[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    child: Icon(
                      vehicle.vehicleType == 'car' ? Icons.directions_car : Icons.two_wheeler,
                      color: Colors.white,
                    ),
                  ),
                  title: Text(vehicle.displayName),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Placa: ${vehicle.plate}'),
                      Text(
                        '${_getVehicleTypeLabel(vehicle.vehicleType)} - ${_getFuelTypeLabel(vehicle.fuelType)}',
                        style: TextStyle(color: Colors.grey[600], fontSize: 12),
                      ),
                    ],
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'edit') {
                        _showAddEditDialog(vehicle: vehicle);
                      } else if (value == 'delete') {
                        _deleteVehicle(vehicle);
                      }
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(Icons.edit, size: 20),
                            SizedBox(width: 8),
                            Text('Editar'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete, size: 20, color: Colors.red),
                            SizedBox(width: 8),
                            Text('Eliminar', style: TextStyle(color: Colors.red)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  isThreeLine: true,
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, s) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.cloud_off_rounded, size: 64, color: Colors.grey),
                const SizedBox(height: 16),
                const Text(
                  'No pudimos cargar tus vehículos',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  e is ApiException ? e.message : 'Verifica tu conexión e intenta de nuevo',
                  style: const TextStyle(color: Colors.grey),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: () => ref.invalidate(vehiclesProvider),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddEditDialog(),
        child: const Icon(Icons.add),
      ),
    );
  }
}
