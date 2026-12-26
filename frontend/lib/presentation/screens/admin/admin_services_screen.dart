import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/format.dart';
import '../../../data/models/service_model.dart';
import '../../../data/repositories/service_repository.dart';
import '../../providers/auth_provider.dart';
import '../../themes/app_theme.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/service_icon.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/ui.dart';
import '../../widgets/ui_header.dart';

final serviceRepositoryProvider = Provider<ServiceRepository>((ref) {
  return ServiceRepository(ref.read(apiClientProvider));
});

final adminServicesProvider = FutureProvider<List<Service>>((ref) async {
  final repository = ref.read(serviceRepositoryProvider);
  return repository.getServices();
});

class AdminServicesScreen extends ConsumerStatefulWidget {
  const AdminServicesScreen({super.key});

  @override
  ConsumerState<AdminServicesScreen> createState() =>
      _AdminServicesScreenState();
}

class _AdminServicesScreenState extends ConsumerState<AdminServicesScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  final _durationController = TextEditingController(text: '30');
  bool _isActive = true;
  Service? _editingService;

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  void _resetForm() {
    _nameController.clear();
    _descriptionController.clear();
    _priceController.clear();
    _durationController.text = '30';
    _isActive = true;
    _editingService = null;
  }

  void _showAddEditDialog({Service? service}) {
    if (service != null) {
      _editingService = service;
      _nameController.text = service.name;
      _descriptionController.text = service.description ?? '';
      _priceController.text = service.basePrice.toStringAsFixed(0);
      _durationController.text = service.durationMinutes.toString();
      _isActive = service.isActive;
    } else {
      _resetForm();
    }
    showDialog(
      context: context,
      barrierColor: AppColors.scrim,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => UiDialogShell(
          chip: 'Catálogo moto',
          title: _editingService != null ? 'Editar servicio' : 'Nuevo servicio',
          onClose: () => Navigator.pop(ctx),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                UiFieldLabel(
                  label: 'Nombre del servicio',
                  child: TextFormField(
                    controller: _nameController,
                    decoration: uiModalInputDecoration(
                        prefixIcon: Icons.build_outlined),
                    validator: (v) => v?.isEmpty ?? true ? 'Requerido' : null,
                  ),
                ),
                const SizedBox(height: 12),
                UiFieldLabel(
                  label: 'Descripción para el motociclista',
                  child: TextFormField(
                    controller: _descriptionController,
                    maxLines: 3,
                    decoration: uiModalInputDecoration(),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: UiFieldLabel(
                        label: 'Tarifa base (COP)',
                        child: TextFormField(
                          controller: _priceController,
                          keyboardType: TextInputType.number,
                          decoration: uiModalInputDecoration(
                              prefixIcon: Icons.attach_money_rounded),
                          validator: (v) {
                            if (v?.isEmpty ?? true) return 'Requerido';
                            if (double.tryParse(v!) == null) {
                              return 'Precio inválido';
                            }
                            return null;
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: UiFieldLabel(
                        label: 'Tiempo estimado',
                        child: TextFormField(
                          controller: _durationController,
                          keyboardType: TextInputType.number,
                          decoration:
                              uiModalInputDecoration(suffixText: 'min'),
                          validator: (v) {
                            if (v?.isEmpty ?? true) return 'Requerido';
                            if (int.tryParse(v!) == null) {
                              return 'Duración inválida';
                            }
                            return null;
                          },
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.input),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Servicio activo',
                                style: AppTypography.titleMd
                                    .copyWith(color: AppColors.textPrimary)),
                            const SizedBox(height: 2),
                            Text(
                              'Visible para solicitar asistencia en la app',
                              style: AppTypography.bodySm
                                  .copyWith(color: AppColors.inkMuted),
                            ),
                          ],
                        ),
                      ),
                      Semantics(
                        label: 'Servicio activo',
                        toggled: _isActive,
                        child: InkWell(
                          onTap: () => setModalState(() => _isActive = !_isActive),
                          customBorder: const CircleBorder(),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _isActive
                                  ? AppColors.primary
                                  : AppColors.card,
                              border: Border.all(
                                color: _isActive
                                    ? AppColors.primary
                                    : AppColors.inputBorder,
                                width: 1.5,
                              ),
                            ),
                            child: _isActive
                                ? const Icon(Icons.check_rounded,
                                    size: 18, color: AppColors.onDark)
                                : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                UiModalActions(
                  confirmLabel: _editingService != null
                      ? 'Guardar servicio'
                      : 'Crear servicio',
                  onCancel: () => Navigator.pop(ctx),
                  onConfirm: () {
                    if (_formKey.currentState!.validate()) {
                      Navigator.pop(ctx);
                      _saveService();
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _saveService() async {
    final repository = ref.read(serviceRepositoryProvider);
    bool success = false;
    try {
      if (_editingService != null) {
        await repository.updateService(
          _editingService!.id,
          name: _nameController.text,
          description: _descriptionController.text.isNotEmpty
              ? _descriptionController.text
              : null,
          basePrice: double.parse(_priceController.text),
          durationMinutes: int.parse(_durationController.text),
          isActive: _isActive,
        );
      } else {
        await repository.createService(
          name: _nameController.text,
          description: _descriptionController.text.isNotEmpty
              ? _descriptionController.text
              : null,
          basePrice: double.parse(_priceController.text),
          durationMinutes: int.parse(_durationController.text),
          isActive: _isActive,
        );
      }
      success = true;
    } catch (e) {
      success = false;
    }
    if (mounted) {
      ref.invalidate(adminServicesProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(success
              ? (_editingService != null ? 'Servicio actualizado' : 'Servicio creado')
              : 'Error al guardar'),
          backgroundColor: success ? AppColors.success : AppColors.danger,
        ),
      );
    }
    _resetForm();
  }

  Future<void> _deleteService(Service service) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar servicio'),
        content: Text('¿Está seguro de eliminar "${service.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.onDangerContainer),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        await ref.read(serviceRepositoryProvider).deleteService(service.id);
        if (mounted) {
          ref.invalidate(adminServicesProvider);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('Servicio eliminado'),
                backgroundColor: AppColors.success),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('Error al eliminar'),
                backgroundColor: AppColors.danger),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final servicesAsync = ref.watch(adminServicesProvider);

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          AdminTopHeader(
            onProfile: () => context.push('/profile'),
            onLogout: () async {
              await ref.read(authStateProvider.notifier).logout();
              if (context.mounted) context.go('/login');
            },
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Gestionar servicios',
                          style: AppTypography.headlineMd
                              .copyWith(color: AppColors.textPrimary)),
                      Text('Catálogo y tarifas moto',
                          style: AppTypography.bodySm
                              .copyWith(color: AppColors.inkMuted)),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.refresh_rounded),
                  tooltip: 'Actualizar',
                  onPressed: () => ref.invalidate(adminServicesProvider),
                ),
                UiPrimaryButton(
                  label: 'Nuevo',
                  icon: Icons.add_rounded,
                  expanded: false,
                  onPressed: () => _showAddEditDialog(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          servicesAsync.when(
            data: (services) {
              if (services.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(32),
                  child: UiCard(
                    child: Column(
                      children: [
                        const Icon(Icons.build_outlined,
                            color: AppColors.inkMuted, size: 40),
                        const SizedBox(height: 12),
                        Text('No hay servicios registrados',
                            style: AppTypography.headlineMd
                                .copyWith(color: AppColors.textPrimary)),
                        const SizedBox(height: 12),
                        UiPrimaryButton(
                          label: 'Agregar servicio',
                          icon: Icons.add_rounded,
                          expanded: false,
                          onPressed: () => _showAddEditDialog(),
                        ),
                      ],
                    ),
                  ),
                );
              }
              return Column(
                children: [
                  for (final service in services)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: _ServiceCard(
                        service: service,
                        onEdit: () => _showAddEditDialog(service: service),
                        onDelete: () => _deleteService(service),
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
                    'No pudimos cargar los servicios',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    e is ApiException ? e.message : 'Verifica tu conexión',
                    style: const TextStyle(color: AppColors.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: OutlinedButton.icon(
                      onPressed: () => ref.invalidate(adminServicesProvider),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Reintentar'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: const AppBottomNav(current: AppTab.tercera),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  final Service service;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ServiceCard({
    required this.service,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return UiCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
                    Text(
                      '${formatCop(service.basePrice)} · ${service.durationMinutes} min',
                      style: AppTypography.bodySm
                          .copyWith(color: AppColors.inkMuted),
                    ),
                  ],
                ),
              ),
              UiBadge(
                label: service.isActive ? 'Activo' : 'Inactivo',
                background: service.isActive
                    ? AppColors.successContainer
                    : AppColors.surfaceContainer,
                foreground: service.isActive
                    ? AppColors.onSuccessContainer
                    : AppColors.onSurfaceContainer,
              ),
            ],
          ),
          if (service.description != null && service.description!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              service.description!,
              style: AppTypography.bodySm.copyWith(color: AppColors.inkMuted),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Editar'),
              ),
              TextButton.icon(
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline_rounded,
                    size: 18, color: AppColors.onDangerContainer),
                label: const Text('Eliminar',
                    style: TextStyle(color: AppColors.onDangerContainer)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
