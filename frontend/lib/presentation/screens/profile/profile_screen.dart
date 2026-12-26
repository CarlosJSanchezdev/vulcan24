import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/models/emergency_contact_model.dart';
import '../../../data/models/technician_model.dart';
import '../../../data/models/user_model.dart';
import '../../../data/models/vehicle_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/service_provider.dart';
import '../../providers/sos_provider.dart';
import '../../themes/app_theme.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/ui.dart';
import '../../widgets/ui_header.dart';

/// Perfil del técnico: especialidad y disponibilidad (para el diseño de
/// "Perfil técnico"). Solo se consulta cuando el usuario es técnico.
final technicianProfileProvider = FutureProvider<Technician?>((ref) async {
  final user = ref.watch(authStateProvider).user;
  if (user?.technicianId == null) return null;
  return ref.read(technicianRepositoryProvider).getTechnician(user!.technicianId!);
});

/// Pestaña "Perfil" (rediseño Stitch + F6): datos del usuario, edición de
/// perfil, seguridad vial (Moto SOS), enlaces legales y cierre de sesión.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  static const _roleLabels = {
    'client': 'Motociclista',
    'technician': 'Técnico certificado',
    'service_center': 'Centro de servicio',
    'admin': 'Administrador',
  };

  static String _versionLabel(String? role) {
    switch (role) {
      case 'technician':
        return 'RoadAssist Colombia · Técnico Moto';
      case 'admin':
        return 'RoadAssist Colombia · Administración';
      case 'service_center':
        return 'RoadAssist Colombia · Centro de servicio';
      default:
        return 'RoadAssist Colombia · Versión 2.4 Moto';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).user;
    final role = user?.role ?? 'client';
    final isClient = role == 'client';
    final isTechnician = role == 'technician';

    final vehiclesAsync = ref.watch(vehiclesProvider);
    final contactsAsync = ref.watch(emergencyContactsProvider);
    final technicianAsync = ref.watch(technicianProfileProvider);

    final vehicles = vehiclesAsync.valueOrNull ?? const <Vehicle>[];
    final primary = primaryVehicleOf(vehicles, user?.primaryVehicleId);
    final contacts = contactsAsync.valueOrNull ?? const <EmergencyContact>[];
    final technician = technicianAsync.valueOrNull;

    final name = user?.name ?? 'Usuario';
    final roleLabel = _roleLabels[role] ?? 'Motociclista';

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(vehiclesProvider);
          ref.invalidate(emergencyContactsProvider);
          if (isTechnician) ref.invalidate(technicianProfileProvider);
          await ref.read(authStateProvider.notifier).refreshUser();
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            if (isClient)
              UiHeader(
                name: name.split(' ').first,
                vehicleLabel: primary == null
                    ? null
                    : '${primary.brand} ${primary.model} · ${primary.plate}',
                onAvatarTap: null,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    UiCircleIconButton(
                      icon: Icons.my_location_rounded,
                      tooltip: 'Mecánicos cerca',
                      onPressed: () =>
                          ScaffoldMessenger.of(context).showSnackBar(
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
              )
            else if (isTechnician)
              _TechnicianHeader(
                name: name,
                available: user?.technicianAvailability ?? false,
                onRefresh: () {
                  ref.invalidate(technicianProfileProvider);
                  ref.read(authStateProvider.notifier).refreshUser();
                },
                onLocation: () => context.push('/technician/available'),
              )
            else
              _AdminHeader(
                role: role,
                onProfile: () => context.push('/profile'),
                onLogout: () async {
                  await ref.read(authStateProvider.notifier).logout();
                  if (context.mounted) context.go('/login');
                },
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Text(
                isTechnician ? 'Perfil técnico' : 'Perfil',
                style: AppTypography.displayLg
                    .copyWith(color: AppColors.textPrimary),
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _ProfileCard(
                user: user,
                roleLabel: roleLabel,
                role: role,
                primaryVehicle: primary,
                technician: technician,
                onEdit: () => _showEditProfileDialog(
                  context,
                  ref,
                  vehicles: vehicles,
                  contacts: contacts,
                ),
              ),
            ),
            if (isClient) ...[
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text('Seguridad vial',
                    style: AppTypography.headlineMd
                        .copyWith(color: AppColors.textPrimary)),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: UiCard(
                  padding: const EdgeInsets.all(16),
                  onTap: () => context.push('/emergency-contacts'),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.dangerContainer,
                          borderRadius: BorderRadius.circular(AppRadius.tile),
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          'SOS',
                          style: TextStyle(
                            color: AppColors.onDangerContainer,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Contactos de emergencia',
                                style: AppTypography.titleMd
                                    .copyWith(color: AppColors.textPrimary)),
                            const SizedBox(height: 2),
                            Text(
                              contacts.isEmpty
                                  ? 'Agrega un contacto para alertas Moto SOS'
                                  : '${contacts.length} ${contacts.length == 1 ? 'contacto activo' : 'contactos activos'} para alertas Moto SOS',
                              style: AppTypography.bodySm
                                  .copyWith(color: AppColors.inkMuted),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded,
                          color: AppColors.inkMuted),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text('Legal',
                  style: AppTypography.headlineMd
                      .copyWith(color: AppColors.textPrimary)),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: UiCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _LegalTile(
                      icon: Icons.description_outlined,
                      label: 'Aviso legal',
                      onTap: () => context.push('/legal/aviso'),
                    ),
                    const Divider(height: 1, color: AppColors.divider),
                    _LegalTile(
                      icon: Icons.privacy_tip_outlined,
                      label: 'Política de privacidad',
                      onTap: () => context.push('/legal/privacidad'),
                    ),
                    const Divider(height: 1, color: AppColors.divider),
                    _LegalTile(
                      icon: Icons.gavel_rounded,
                      label: 'Términos y condiciones',
                      onTap: () => context.push('/legal/terminos'),
                    ),
                    const Divider(height: 1, color: AppColors.divider),
                    _LegalTile(
                      icon: Icons.cookie_outlined,
                      label: 'Aviso de cookies',
                      onTap: () => context.push('/legal/cookies'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _LogoutButton(
                onPressed: () async {
                  await ref.read(authStateProvider.notifier).logout();
                  if (context.mounted) context.go('/login');
                },
              ),
            ),
            const SizedBox(height: 20),
            Center(
              child: Text(
                _versionLabel(role),
                style: AppTypography.bodySm.copyWith(color: AppColors.inkMuted),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const AppBottomNav(current: AppTab.perfil),
    );
  }

  Future<void> _showEditProfileDialog(
    BuildContext context,
    WidgetRef ref, {
    required List<Vehicle> vehicles,
    required List<EmergencyContact> contacts,
  }) async {
    final result = await showDialog<String>(
      context: context,
      barrierColor: AppColors.scrim,
      builder: (ctx) => _EditProfileDialog(
        user: ref.read(authStateProvider).user,
        vehicles: vehicles,
        contacts: contacts,
      ),
    );
    if (!context.mounted) return;
    if (result == 'saved') {
      ref.invalidate(vehiclesProvider);
      ref.invalidate(emergencyContactsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Perfil actualizado'),
          backgroundColor: AppColors.success,
        ),
      );
    } else if (result == 'contacts') {
      ref.invalidate(emergencyContactsProvider);
      context.push('/emergency-contacts');
    }
  }
}

// ---------------------------------------------------------------------------
// Cabeceras por rol
// ---------------------------------------------------------------------------

class _TechnicianHeader extends StatelessWidget {
  final String name;
  final bool available;
  final VoidCallback onRefresh;
  final VoidCallback onLocation;

  const _TechnicianHeader({
    required this.name,
    required this.available,
    required this.onRefresh,
    required this.onLocation,
  });

  @override
  Widget build(BuildContext context) {
    final initial =
        name.trim().isEmpty ? 'T' : name.trim().substring(0, 1).toUpperCase();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: AppColors.primaryContainer,
            child: Text(
              initial,
              style: const TextStyle(
                color: AppColors.onPrimaryContainer,
                fontWeight: FontWeight.w700,
                fontSize: 17,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.headlineMd
                        .copyWith(color: AppColors.textPrimary)),
                const SizedBox(height: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.successContainer,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: available
                              ? AppColors.success
                              : AppColors.inkMuted,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        available ? 'Disponible' : 'Pausado',
                        style: AppTypography.labelSm
                            .copyWith(color: AppColors.onSuccessContainer),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          UiCircleIconButton(
            icon: Icons.refresh_rounded,
            tooltip: 'Actualizar',
            onPressed: onRefresh,
          ),
          const SizedBox(width: 8),
          UiCircleIconButton(
            icon: Icons.my_location_rounded,
            tooltip: 'Ir a disponibles',
            onPressed: onLocation,
          ),
        ],
      ),
    );
  }
}

class _AdminHeader extends StatelessWidget {
  final String role;
  final VoidCallback onProfile;
  final VoidCallback onLogout;

  const _AdminHeader({
    required this.role,
    required this.onProfile,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    final isCenter = role == 'service_center';
    final title = isCenter ? 'Centro de servicio' : 'Administración';
    final subtitle = isCenter
        ? 'Panel de tu centro'
        : 'Panel de control RoadAssist';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: AppColors.textPrimary,
            child: Text(
              title.substring(0, 1).toUpperCase(),
              style: const TextStyle(
                color: AppColors.onDark,
                fontWeight: FontWeight.w700,
                fontSize: 17,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: AppTypography.headlineMd
                        .copyWith(color: AppColors.textPrimary)),
                const SizedBox(height: 2),
                Text(subtitle,
                    style: AppTypography.bodySm
                        .copyWith(color: AppColors.inkMuted)),
              ],
            ),
          ),
          UiCircleIconButton(
            icon: Icons.person_outline_rounded,
            tooltip: 'Perfil',
            onPressed: onProfile,
          ),
          const SizedBox(width: 8),
          UiCircleIconButton(
            icon: Icons.logout_rounded,
            tooltip: 'Cerrar sesión',
            onPressed: onLogout,
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tarjeta de usuario (oscura) por rol
// ---------------------------------------------------------------------------

class _ProfileCard extends StatelessWidget {
  final User? user;
  final String roleLabel;
  final String role;
  final Vehicle? primaryVehicle;
  final Technician? technician;
  final VoidCallback onEdit;

  const _ProfileCard({
    required this.user,
    required this.roleLabel,
    required this.role,
    required this.primaryVehicle,
    required this.technician,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final name = user?.name ?? 'Usuario';
    final email = user?.email;
    final phone = user?.phone;
    final initial =
        name.trim().isEmpty ? 'U' : name.trim().substring(0, 1).toUpperCase();
    final isTechnician = role == 'technician';
    final specialty =
        technician?.specialty ?? (isTechnician ? 'Mecánica general' : null);
    final rating = technician?.rating;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.textPrimary,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppColors.navShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: AppColors.primary,
                child: Text(
                  initial,
                  style: const TextStyle(
                    color: AppColors.onDark,
                    fontWeight: FontWeight.w700,
                    fontSize: 22,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: AppTypography.headlineMd
                            .copyWith(color: AppColors.onDark)),
                    if (email != null) ...[
                      const SizedBox(height: 2),
                      Text(email,
                          style: AppTypography.bodySm
                              .copyWith(color: AppColors.onDarkMuted)),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (phone != null && phone.isNotEmpty)
                          Text(phone,
                              style: AppTypography.bodySm.copyWith(
                                  color: AppColors.onDarkMuted)),
                        UiBadge(
                          label: roleLabel,
                          background: AppColors.onDark,
                          foreground: AppColors.textPrimary,
                        ),
                        if (isTechnician && rating != null && rating > 0)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.star_rounded,
                                  size: 16, color: Color(0xFFFBBF24)),
                              const SizedBox(width: 4),
                              Text(rating.toStringAsFixed(1),
                                  style: AppTypography.labelSm
                                      .copyWith(color: AppColors.onDark)),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Semantics(
                button: true,
                label: 'Editar perfil',
                child: Material(
                  color: AppColors.darkCardElevated,
                  shape: const CircleBorder(),
                  child: InkWell(
                    onTap: onEdit,
                    customBorder: const CircleBorder(),
                    child: const SizedBox(
                      width: 44,
                      height: 44,
                      child: Icon(Icons.edit_outlined,
                          color: AppColors.onDark, size: 20),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (isTechnician) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.darkCard,
                borderRadius: BorderRadius.circular(AppRadius.tile),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _DarkStat(
                      label: 'Especialidad',
                      value: specialty ?? 'Mecánica general',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _DarkStat(
                      label: 'Estado',
                      value: (user?.technicianAvailability ?? false)
                          ? 'Disponible'
                          : 'Pausado',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DarkStat extends StatelessWidget {
  final String label;
  final String value;

  const _DarkStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style:
                AppTypography.labelSm.copyWith(color: AppColors.onDarkMuted)),
        const SizedBox(height: 2),
        Text(value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.titleMd.copyWith(color: AppColors.onDark)),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Modal "Editar perfil" (F6)
// ---------------------------------------------------------------------------

class _EditProfileDialog extends ConsumerStatefulWidget {
  final User? user;
  final List<Vehicle> vehicles;
  final List<EmergencyContact> contacts;

  const _EditProfileDialog({
    required this.user,
    required this.vehicles,
    required this.contacts,
  });

  @override
  ConsumerState<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends ConsumerState<_EditProfileDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  int? _primaryVehicleId;
  bool _saving = false;
  String? _error;

  static const _roleLabels = {
    'client': 'Motociclista',
    'technician': 'Mecánico',
    'service_center': 'Centro de servicio',
    'admin': 'Administrador',
  };

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.user?.name ?? '');
    _phoneController = TextEditingController(text: widget.user?.phone ?? '');
    final primary =
        primaryVehicleOf(widget.vehicles, widget.user?.primaryVehicleId);
    _primaryVehicleId = primary?.id ?? 0;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await ref.read(authStateProvider.notifier).updateProfile(
          name: _nameController.text.trim(),
          phone: _phoneController.text.trim(),
          primaryVehicleId: _primaryVehicleId,
        );
    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context, 'saved');
    } else {
      setState(() {
        _saving = false;
        _error = error.replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = widget.user?.role ?? 'client';
    final isClient = role == 'client';
    final contacts = widget.contacts;
    final firstContact = contacts.isEmpty ? null : contacts.first;

    return UiDialogShell(
      chip: _roleLabels[role] ?? 'Motociclista',
      title: 'Editar perfil',
      onClose: () => Navigator.pop(context, 'cancel'),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            UiFieldLabel(
              label: 'Nombre completo',
              child: TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: uiModalInputDecoration(
                    prefixIcon: Icons.person_outline_rounded),
                validator: (v) {
                  if ((v ?? '').trim().isEmpty) return 'Ingrese su nombre';
                  if (v!.trim().length < 2) return 'Mínimo 2 caracteres';
                  return null;
                },
              ),
            ),
            const SizedBox(height: 12),
            UiFieldLabel(
              label: 'Correo electrónico',
              child: TextFormField(
                initialValue: widget.user?.email ?? '',
                enabled: false,
                decoration: uiModalInputDecoration(
                    prefixIcon: Icons.mail_outline_rounded),
              ),
            ),
            const SizedBox(height: 12),
            UiFieldLabel(
              label: 'Teléfono celular',
              child: TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration:
                    uiModalInputDecoration(prefixIcon: Icons.call_outlined),
                validator: (v) {
                  final phone = (v ?? '').trim();
                  if (phone.isEmpty) return null;
                  final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
                  if (digits.length < 7 || digits.length > 15) {
                    return 'Teléfono inválido';
                  }
                  return null;
                },
              ),
            ),
            if (isClient && widget.vehicles.isNotEmpty) ...[
              const SizedBox(height: 12),
              UiFieldLabel(
                label: 'Motocicleta principal',
                child: DropdownButtonFormField<int>(
                  value: _primaryVehicleId ?? 0,
                  isExpanded: true,
                  icon: const Icon(Icons.expand_more_rounded,
                      color: AppColors.inkMuted),
                  decoration: uiModalInputDecoration(
                      prefixIcon: Icons.two_wheeler_rounded),
                  items: [
                    const DropdownMenuItem(
                      value: 0,
                      child: Text('Sin moto principal'),
                    ),
                    for (final v in widget.vehicles)
                      DropdownMenuItem(
                        value: v.id,
                        child: Text(
                          '${v.brand} ${v.model} · ${v.plate}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) => setState(() => _primaryVehicleId = v ?? 0),
                ),
              ),
            ],
            if (isClient) ...[
              const SizedBox(height: 12),
              UiFieldLabel(
                label: 'Contacto de emergencia SOS',
                child: InkWell(
                  onTap: () => Navigator.pop(context, 'contacts'),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: InputDecorator(
                    decoration: uiModalInputDecoration(
                      prefixIcon: Icons.sos_rounded,
                      suffixIcon: const Icon(Icons.chevron_right_rounded,
                          color: AppColors.inkMuted),
                    ),
                    child: Text(
                      firstContact != null
                          ? '${firstContact.name} · ${firstContact.phone}'
                          : 'Agregar contacto de emergencia',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyMd.copyWith(
                        color: firstContact != null
                            ? AppColors.textPrimary
                            : AppColors.inkMuted,
                      ),
                    ),
                  ),
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: AppTypography.bodySm
                    .copyWith(color: AppColors.onDangerContainer),
              ),
            ],
            const SizedBox(height: 16),
            UiModalActions(
              confirmLabel: 'Guardar cambios',
              loading: _saving,
              onCancel: () => Navigator.pop(context, 'cancel'),
              onConfirm: _save,
            ),
          ],
        ),
      ),
    );
  }
}

class _LogoutButton extends StatelessWidget {
  final VoidCallback onPressed;

  const _LogoutButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.dangerContainer,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: const SizedBox(
          height: 52,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.logout_rounded,
                  size: 20, color: AppColors.onDangerContainer),
              SizedBox(width: 8),
              Text(
                'Cerrar sesión',
                style: TextStyle(
                  color: AppColors.onDangerContainer,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LegalTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _LegalTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: AppColors.primary),
      title: Text(label, style: AppTypography.titleMd),
      trailing:
          const Icon(Icons.chevron_right_rounded, color: AppColors.inkMuted),
      onTap: onTap,
      minVerticalPadding: 14,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
    );
  }
}
