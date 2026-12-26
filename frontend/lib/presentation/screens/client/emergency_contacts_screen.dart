import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../data/models/emergency_contact_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/sos_provider.dart';
import '../../themes/app_theme.dart';
import '../../widgets/ui.dart';

/// Contactos de emergencia para Moto SOS (F6). Se guardan hasta 5 y se usan
/// para avisar por WhatsApp/SMS con la ubicación cuando se activa el SOS.
class EmergencyContactsScreen extends ConsumerStatefulWidget {
  const EmergencyContactsScreen({super.key});

  @override
  ConsumerState<EmergencyContactsScreen> createState() =>
      _EmergencyContactsScreenState();
}

class _EmergencyContactsScreenState
    extends ConsumerState<EmergencyContactsScreen> {
  static const _maxContacts = 5;
  bool _saving = false;

  Future<void> _showForm({EmergencyContact? contact}) async {
    final nameController = TextEditingController(text: contact?.name ?? '');
    final phoneController = TextEditingController(text: contact?.phone ?? '');
    final relationshipController =
        TextEditingController(text: contact?.relationship ?? '');
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    contact == null ? 'Nuevo contacto' : 'Editar contacto',
                    style: AppTypography.headlineMd
                        .copyWith(color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: nameController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Nombre completo'),
                    validator: (v) {
                      if ((v ?? '').trim().isEmpty) return 'Ingrese el nombre';
                      if (v!.trim().length > 100) return 'Máximo 100 caracteres';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Teléfono',
                      hintText: '+57 300 000 0000',
                    ),
                    validator: (v) {
                      final phone = (v ?? '').trim();
                      if (phone.isEmpty) return 'Ingrese el teléfono';
                      final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
                      if (digits.length < 7 || digits.length > 15) {
                        return 'Teléfono inválido (7 a 15 dígitos)';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: relationshipController,
                    decoration: const InputDecoration(
                      labelText: 'Parentesco (opcional)',
                      hintText: 'Hermana, Amigo, Vecino…',
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Cancelar'),
                      ),
                      const SizedBox(width: 8),
                      UiPrimaryButton(
                        label: 'Guardar',
                        expanded: false,
                        loading: _saving,
                        onPressed: () async {
                          if (!formKey.currentState!.validate()) return;
                          final ok = await _save(
                            contact: contact,
                            name: nameController.text.trim(),
                            phone: phoneController.text.trim(),
                            relationship: relationshipController.text.trim(),
                          );
                          if (ok && ctx.mounted) Navigator.pop(ctx, true);
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (saved == true && mounted) {
      ref.invalidate(emergencyContactsProvider);
      ref.invalidate(sosStatusProvider);
    }
  }

  Future<bool> _save({
    EmergencyContact? contact,
    required String name,
    required String phone,
    required String relationship,
  }) async {
    setState(() => _saving = true);
    try {
      final repo = ref.read(emergencyContactRepositoryProvider);
      if (contact == null) {
        await repo.createContact(
          name: name,
          phone: phone,
          relationship: relationship.isEmpty ? null : relationship,
        );
      } else {
        await repo.updateContact(
          contact.id,
          name: name,
          phone: phone,
          relationship: relationship.isEmpty ? null : relationship,
        );
      }
      return true;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is ApiException ? e.message : 'No se pudo guardar el contacto',
            ),
            backgroundColor: AppColors.danger,
          ),
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete(EmergencyContact contact) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar contacto'),
        content: Text('¿Eliminar a ${contact.name} de tus contactos de emergencia?'),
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
      await ref.read(emergencyContactRepositoryProvider).deleteContact(contact.id);
      if (!mounted) return;
      ref.invalidate(emergencyContactsProvider);
      ref.invalidate(sosStatusProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Contacto eliminado'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is ApiException ? e.message : 'No se pudo eliminar el contacto',
            ),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final contactsAsync = ref.watch(emergencyContactsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Contactos de emergencia')),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(emergencyContactsProvider),
        child: contactsAsync.when(
          data: (contacts) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              UiCard(
                color: AppColors.dangerContainer,
                side: const BorderSide(color: AppColors.dangerContainer),
                child: Row(
                  children: [
                    const Icon(Icons.sos_rounded,
                        color: AppColors.onDangerContainer, size: 24),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Al activar Moto SOS podrás avisar a estos contactos por WhatsApp o SMS con tu ubicación.',
                        style: AppTypography.bodySm
                            .copyWith(color: AppColors.onDangerContainer),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (contacts.isEmpty)
                UiCard(
                  child: Column(
                    children: [
                      const Icon(Icons.contact_emergency_outlined,
                          color: AppColors.inkMuted, size: 40),
                      const SizedBox(height: 12),
                      Text('Aún no tienes contactos de emergencia',
                          textAlign: TextAlign.center,
                          style: AppTypography.headlineMd
                              .copyWith(color: AppColors.textPrimary)),
                      const SizedBox(height: 4),
                      Text(
                        'Agrega al menos uno para que Moto SOS pueda avisar tu ubicación.',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySm
                            .copyWith(color: AppColors.inkMuted),
                      ),
                      const SizedBox(height: 16),
                      UiPrimaryButton(
                        label: 'Agregar contacto',
                        icon: Icons.add_rounded,
                        expanded: false,
                        onPressed: () => _showForm(),
                      ),
                    ],
                  ),
                )
              else ...[
                for (final c in contacts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _ContactCard(
                      contact: c,
                      onEdit: () => _showForm(contact: c),
                      onDelete: () => _delete(c),
                    ),
                  ),
                const SizedBox(height: 8),
                if (contacts.length < _maxContacts)
                  OutlinedButton.icon(
                    onPressed: () => _showForm(),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Agregar contacto'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      shape: const StadiumBorder(),
                      textStyle: AppTypography.labelLg,
                    ),
                  )
                else
                  Text(
                    'Límite alcanzado: 5 contactos de emergencia.',
                    textAlign: TextAlign.center,
                    style: AppTypography.bodySm.copyWith(color: AppColors.inkMuted),
                  ),
              ],
            ],
          ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, s) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.cloud_off_rounded,
                      size: 56, color: AppColors.inkMuted),
                  const SizedBox(height: 12),
                  Text(
                    e is ApiException ? e.message : 'Verifica tu conexión',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: () => ref.invalidate(emergencyContactsProvider),
                    icon: const Icon(Icons.refresh_rounded),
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
}

class _ContactCard extends StatelessWidget {
  final EmergencyContact contact;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ContactCard({
    required this.contact,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return UiCard(
      padding: const EdgeInsets.all(14),
      onTap: onEdit,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.dangerContainer,
              borderRadius: BorderRadius.circular(AppRadius.tile),
            ),
            child: const Icon(Icons.person_rounded,
                color: AppColors.onDangerContainer, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(contact.name,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.titleMd),
                    ),
                    if (contact.relationship != null &&
                        contact.relationship!.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text('· ${contact.relationship}',
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodySm
                                .copyWith(color: AppColors.inkMuted)),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(contact.phone,
                    style: AppTypography.bodySm
                        .copyWith(color: AppColors.inkMuted)),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Opciones de ${contact.name}',
            onSelected: (v) => v == 'edit' ? onEdit() : onDelete(),
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'edit', child: Text('Editar')),
              PopupMenuItem(value: 'delete', child: Text('Eliminar')),
            ],
          ),
        ],
      ),
    );
  }
}
