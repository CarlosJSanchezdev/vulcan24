import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/models/rate_model.dart';
import '../../../data/models/service_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/rate_provider.dart';
import '../../../core/network/api_exception.dart';
import '../../themes/app_theme.dart';
import '../../widgets/skeleton.dart';

final servicesListProvider = FutureProvider<List<Service>>((ref) async {
  return ref.read(serviceRepositoryProvider).getServices();
});

class AdminTariffsScreen extends ConsumerWidget {
  const AdminTariffsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ratesAsync = ref.watch(ratesProvider);
    final servicesAsync = ref.watch(servicesListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tarifas'),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Nueva tarifa',
            onPressed: () => _showRateForm(context, ref, null, servicesAsync.value),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(ratesProvider);
          ref.invalidate(servicesListProvider);
        },
        child: ratesAsync.when(
          data: (rates) {
            if (rates.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('No hay tarifas. Toca + para crear la primera.', textAlign: TextAlign.center),
                ),
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: rates.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) => _RateCard(
                rate: rates[index],
                services: servicesAsync.value ?? const [],
                onEdit: () => _showRateForm(context, ref, rates[index], servicesAsync.value),
                onDelete: () => _confirmDelete(context, ref, rates[index]),
              ),
            );
          },
          loading: () => const SkeletonList(),
          error: (e, s) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off_rounded, size: 48, color: AppColors.textSecondary),
                  const SizedBox(height: 12),
                  const Text(
                    'No pudimos cargar las tarifas',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    e is ApiException ? e.message : 'Verifica tu conexión e intenta de nuevo',
                    style: const TextStyle(color: AppColors.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: () => ref.invalidate(ratesProvider),
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showRateForm(BuildContext context, WidgetRef ref, Rate? rate, List<Service>? services) async {
    if (services == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cargando servicios...'), backgroundColor: AppColors.warning),
      );
      return;
    }
    if (services.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No hay servicios disponibles. Crea servicios primero.'), backgroundColor: AppColors.danger),
      );
      return;
    }
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _RateFormSheet(rate: rate, services: services),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref, Rate rate) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar tarifa'),
        content: Text('¿Eliminar la tarifa de "${rate.serviceName ?? 'servicio'}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ref.read(rateRepositoryProvider).deleteRate(rate.id);
      ref.invalidate(ratesProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tarifa eliminada'), backgroundColor: AppColors.success),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is ApiException ? e.message : 'No se pudo eliminar la tarifa',
            ),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }
}

class _RateCard extends StatelessWidget {
  final Rate rate;
  final List<Service> services;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _RateCard({
    required this.rate,
    required this.services,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  // Blanco encima: success 5.13:1 / textSecondary 6.39:1.
                  backgroundColor: rate.active ? AppColors.success : AppColors.textSecondary,
                  child: const Icon(Icons.attach_money, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        rate.serviceName ?? 'Servicio #${rate.serviceId}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      if (!rate.active)
                        const Text(
                          'INACTIVA',
                          style: TextStyle(color: AppColors.danger, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.edit, size: 20),
                  onPressed: onEdit,
                  tooltip: 'Editar',
                ),
                IconButton(
                  icon: const Icon(Icons.delete, size: 20, color: AppColors.danger),
                  onPressed: onDelete,
                  tooltip: 'Eliminar',
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                _Chip(label: 'Base', value: '\$${rate.basePrice.toStringAsFixed(0)}'),
                _Chip(label: 'km', value: '\$${rate.perKmPrice.toStringAsFixed(0)}'),
                _Chip(label: 'h', value: '\$${rate.perHourPrice.toStringAsFixed(0)}'),
                if (rate.nightSurchargePct > 0)
                  _Chip(label: 'Noche', value: '+${rate.nightSurchargePct.toStringAsFixed(0)}%'),
                if (rate.weekendSurchargePct > 0)
                  _Chip(label: 'Fin de semana', value: '+${rate.weekendSurchargePct.toStringAsFixed(0)}%'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final String value;
  const _Chip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.secondaryLight,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: '$label: ', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            TextSpan(text: value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}

class _RateFormSheet extends ConsumerStatefulWidget {
  final Rate? rate;
  final List<Service> services;

  const _RateFormSheet({this.rate, required this.services});

  @override
  ConsumerState<_RateFormSheet> createState() => _RateFormSheetState();
}

class _RateFormSheetState extends ConsumerState<_RateFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late int? _serviceId;
  late TextEditingController _basePrice;
  late TextEditingController _perKmPrice;
  late TextEditingController _perHourPrice;
  late TextEditingController _nightPct;
  late TextEditingController _weekendPct;
  late bool _active;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _serviceId = widget.rate?.serviceId;
    _basePrice = TextEditingController(text: widget.rate?.basePrice.toStringAsFixed(0) ?? '');
    _perKmPrice = TextEditingController(text: widget.rate?.perKmPrice.toStringAsFixed(0) ?? '0');
    _perHourPrice = TextEditingController(text: widget.rate?.perHourPrice.toStringAsFixed(0) ?? '0');
    _nightPct = TextEditingController(text: widget.rate?.nightSurchargePct.toStringAsFixed(0) ?? '0');
    _weekendPct = TextEditingController(text: widget.rate?.weekendSurchargePct.toStringAsFixed(0) ?? '0');
    _active = widget.rate?.active ?? true;
  }

  @override
  void dispose() {
    _basePrice.dispose();
    _perKmPrice.dispose();
    _perHourPrice.dispose();
    _nightPct.dispose();
    _weekendPct.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_serviceId == null) return;
    setState(() => _saving = true);

    final data = {
      'service_id': _serviceId,
      'base_price': double.parse(_basePrice.text),
      'per_km_price': double.parse(_perKmPrice.text.isEmpty ? '0' : _perKmPrice.text),
      'per_hour_price': double.parse(_perHourPrice.text.isEmpty ? '0' : _perHourPrice.text),
      'night_surcharge_pct': double.parse(_nightPct.text.isEmpty ? '0' : _nightPct.text),
      'weekend_surcharge_pct': double.parse(_weekendPct.text.isEmpty ? '0' : _weekendPct.text),
      'active': _active,
    };

    try {
      if (widget.rate == null) {
        await ref.read(rateRepositoryProvider).createRate(data);
      } else {
        await ref.read(rateRepositoryProvider).updateRate(widget.rate!.id, data);
      }
      ref.invalidate(ratesProvider);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.rate == null ? 'Tarifa creada' : 'Tarifa actualizada'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      setState(() => _saving = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is ApiException ? e.message : 'No se pudo guardar la tarifa',
            ),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.rate == null ? 'Nueva tarifa' : 'Editar tarifa',
                style: AppTypography.title,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                value: _serviceId,
                decoration: const InputDecoration(
                  labelText: 'Servicio',
                  border: OutlineInputBorder(),
                ),
                items: widget.services
                    .map((Service s) => DropdownMenuItem<int>(
                          value: s.id,
                          child: Text(s.name),
                        ))
                    .toList(),
                onChanged: (v) => setState(() => _serviceId = v),
                validator: (v) => v == null ? 'Selecciona un servicio' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _basePrice,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Precio base (COP)',
                  border: OutlineInputBorder(),
                  prefixText: '\$ ',
                ),
                validator: (v) {
                  if (v == null || v.isEmpty) return 'Requerido';
                  final n = double.tryParse(v);
                  if (n == null || n < 0) return 'Debe ser un número positivo';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _perKmPrice,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'Recargo/km',
                        border: OutlineInputBorder(),
                        prefixText: '\$ ',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _perHourPrice,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'Recargo/h',
                        border: OutlineInputBorder(),
                        prefixText: '\$ ',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _nightPct,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'Recargo nocturno (%)',
                        border: OutlineInputBorder(),
                        suffixText: '%',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _weekendPct,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'Recargo fin de sem. (%)',
                        border: OutlineInputBorder(),
                        suffixText: '%',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                title: const Text('Activa'),
                value: _active,
                onChanged: (v) => setState(() => _active = v),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _saving ? null : () => Navigator.pop(context),
                      child: const Text('Cancelar'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _saving ? null : _save,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        foregroundColor: Colors.white,
                      ),
                      child: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Text('Guardar'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
