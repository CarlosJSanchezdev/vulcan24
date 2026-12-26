import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/services/contact_service.dart';
import '../../../data/models/emergency_contact_model.dart';
import '../../../data/models/sos_alert_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/sos_provider.dart';
import '../../themes/app_theme.dart';
import '../../widgets/ui.dart';

/// Pantalla de Moto SOS (F6): muestra la alerta activa, la ubicación y los
/// contactos de emergencia para avisarles por WhatsApp/SMS, además de la
/// llamada al 123 y el botón para finalizar el SOS.
class SosScreen extends ConsumerStatefulWidget {
  const SosScreen({super.key});

  @override
  ConsumerState<SosScreen> createState() => _SosScreenState();
}

class _SosScreenState extends ConsumerState<SosScreen> {
  bool _busy = false;
  String? _error;

  Future<bool> _ensureLocationPermission() async {
    final permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      await Geolocator.requestPermission();
    }
    return true;
  }

  Future<void> _activate() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    var latitude = 4.7110;
    var longitude = -74.0721;
    try {
      await _ensureLocationPermission();
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      latitude = pos.latitude;
      longitude = pos.longitude;
    } catch (_) {
      // Sin GPS (web/escritorio): ubicación por defecto (Medellín).
    }
    try {
      final vehicleId = ref.read(authStateProvider).user?.primaryVehicleId;
      await ref.read(sosRepositoryProvider).activate(
            latitude: latitude,
            longitude: longitude,
            vehicleId: vehicleId,
          );
      if (!mounted) return;
      ref.invalidate(sosStatusProvider);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e is ApiException
            ? e.message
            : 'No se pudo activar el SOS. Intenta de nuevo.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resolve(SosAlert alert) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(sosRepositoryProvider).resolve(alert.id);
      if (!mounted) return;
      ref.invalidate(sosStatusProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Moto SOS finalizado'),
          backgroundColor: AppColors.success,
        ),
      );
      if (context.canPop()) context.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _error = e is ApiException
            ? e.message
            : 'No se pudo finalizar el SOS. Intenta de nuevo.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _sosMessage(SosAlert alert) =>
      '🚨 Moto SOS activado. Necesito ayuda urgente. '
      'Mi ubicación: https://maps.google.com/?q=${alert.latitude},${alert.longitude}';

  Future<void> _open(Uri Function() build) async {
    final ok = await ContactService.launchUri(build());
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo abrir la app de contacto en este dispositivo'),
          backgroundColor: AppColors.textPrimary,
        ),
      );
    }
  }

  Future<void> _emergencyCall() async {
    final ok = await ContactService.callEmergency();
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Marca 123 desde tu teléfono'),
          backgroundColor: AppColors.textPrimary,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final statusAsync = ref.watch(sosStatusProvider);

    return Scaffold(
      backgroundColor: AppColors.textPrimary,
      appBar: AppBar(
        backgroundColor: AppColors.textPrimary,
        foregroundColor: AppColors.onDark,
        title: const Text('Moto SOS'),
      ),
      body: SafeArea(
        child: statusAsync.when(
          data: (status) {
            final alert = status.alert;
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                if (alert == null)
                  _InactiveCard(
                    busy: _busy,
                    error: _error,
                    onActivate: _activate,
                  )
                else ...[
                  _ActiveCard(alert: alert),
                  const SizedBox(height: 20),
                  Text('Avisar a tus contactos',
                      style: AppTypography.headlineMd
                          .copyWith(color: AppColors.onDark)),
                  const SizedBox(height: 12),
                  if (status.contacts.isEmpty)
                    _NoContactsCard(
                      onAdd: () => context.push('/emergency-contacts'),
                    )
                  else
                    for (final c in status.contacts)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _SosContactCard(
                          contact: c,
                          alert: alert,
                          onCall: () => _open(
                              () => ContactService.telUri(c.phone)),
                          onSms: () => _open(() => ContactService.smsUri(c.phone,
                              body: _sosMessage(alert))),
                          onWhatsApp: () => _open(() =>
                              ContactService.whatsappUri(c.phone,
                                  text: _sosMessage(alert))),
                        ),
                      ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _emergencyCall,
                    icon: const Icon(Icons.phone_in_talk_rounded),
                    label: const Text('Llamar al 123'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.onDark,
                      side: const BorderSide(color: AppColors.darkCardElevated),
                      minimumSize: const Size.fromHeight(52),
                      shape: const StadiumBorder(),
                      textStyle: AppTypography.labelLg,
                    ),
                  ),
                  const SizedBox(height: 12),
                  UiPrimaryButton(
                    label: 'Finalizar SOS',
                    icon: Icons.check_circle_outline_rounded,
                    loading: _busy,
                    onPressed: () => _resolve(alert),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!,
                        style: AppTypography.bodySm
                            .copyWith(color: _dangerOnDark)),
                  ],
                ],
              ],
            );
          },
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.onDark),
          ),
          error: (e, s) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.cloud_off_rounded,
                      size: 56, color: AppColors.onDarkMuted),
                  const SizedBox(height: 12),
                  Text(
                    e is ApiException ? e.message : 'Verifica tu conexión',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.onDarkMuted),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: () => ref.invalidate(sosStatusProvider),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Reintentar'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.onDark,
                      side: const BorderSide(color: AppColors.darkCardElevated),
                    ),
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

/// Error legible sobre superficies oscuras (rojo claro M3, ~7:1 sobre #141B2B).
const _dangerOnDark = Color(0xFFFFB4AB);

class _InactiveCard extends StatelessWidget {
  final bool busy;
  final String? error;
  final VoidCallback onActivate;

  const _InactiveCard({
    required this.busy,
    required this.error,
    required this.onActivate,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.darkCard,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppColors.navShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.dangerContainer,
                  borderRadius: BorderRadius.circular(AppRadius.tile),
                ),
                child: const Icon(Icons.sos_rounded,
                    color: AppColors.onDangerContainer, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Sin SOS activo',
                        style: AppTypography.headlineMd
                            .copyWith(color: AppColors.onDark)),
                    const SizedBox(height: 2),
                    Text(
                      'Si tienes una emergencia en la vía, activa Moto SOS para compartir tu ubicación.',
                      style: AppTypography.bodySm
                          .copyWith(color: AppColors.onDarkMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          UiPrimaryButton(
            label: 'Activar Moto SOS',
            icon: Icons.sos_rounded,
            loading: busy,
            onPressed: onActivate,
          ),
          if (error != null) ...[
            const SizedBox(height: 12),
            Text(error!,
                style: AppTypography.bodySm
                    .copyWith(color: _dangerOnDark)),
          ],
        ],
      ),
    );
  }
}

class _ActiveCard extends StatelessWidget {
  final SosAlert alert;

  const _ActiveCard({required this.alert});

  String _time(DateTime? dt) {
    if (dt == null) return '--:--';
    final local = dt.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.darkCard,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.danger, width: 1.5),
        boxShadow: AppColors.navShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.dangerContainer,
                  borderRadius: BorderRadius.circular(AppRadius.tile),
                ),
                child: const Icon(Icons.sos_rounded,
                    color: AppColors.onDangerContainer, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('SOS activo desde las ${_time(alert.createdAt)}',
                        style: AppTypography.headlineMd
                            .copyWith(color: AppColors.onDark)),
                    const SizedBox(height: 2),
                    Text('Comparte tu ubicación con tus contactos de emergencia.',
                        style: AppTypography.bodySm
                            .copyWith(color: AppColors.onDarkMuted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.darkCardElevated,
              borderRadius: BorderRadius.circular(AppRadius.tile),
            ),
            child: Row(
              children: [
                const Icon(Icons.location_on_rounded,
                    color: AppColors.primary, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Ubicación registrada',
                          style: AppTypography.labelSm
                              .copyWith(color: AppColors.onDarkMuted)),
                      const SizedBox(height: 2),
                      Text(
                        '${alert.latitude.toStringAsFixed(5)}, ${alert.longitude.toStringAsFixed(5)}',
                        style: AppTypography.titleMd
                            .copyWith(color: AppColors.onDark),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (alert.message != null && alert.message!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(alert.message!,
                style: AppTypography.bodySm
                    .copyWith(color: AppColors.onDarkMuted)),
          ],
        ],
      ),
    );
  }
}

class _NoContactsCard extends StatelessWidget {
  final VoidCallback onAdd;

  const _NoContactsCard({required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.darkCard,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('No tienes contactos de emergencia',
              style: AppTypography.titleMd.copyWith(color: AppColors.onDark)),
          const SizedBox(height: 4),
          Text(
            'Agrega al menos uno para poder avisarle con tu ubicación.',
            style: AppTypography.bodySm.copyWith(color: AppColors.onDarkMuted),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: const Text('Agregar contacto'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.onDark,
              side: const BorderSide(color: AppColors.darkCardElevated),
              minimumSize: const Size.fromHeight(48),
              shape: const StadiumBorder(),
            ),
          ),
        ],
      ),
    );
  }
}

class _SosContactCard extends StatelessWidget {
  final EmergencyContact contact;
  final SosAlert alert;
  final VoidCallback onCall;
  final VoidCallback onSms;
  final VoidCallback onWhatsApp;

  const _SosContactCard({
    required this.contact,
    required this.alert,
    required this.onCall,
    required this.onSms,
    required this.onWhatsApp,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.darkCard,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.darkCardElevated,
                  borderRadius: BorderRadius.circular(AppRadius.tile),
                ),
                child: const Icon(Icons.person_rounded,
                    color: AppColors.onDark, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(contact.name,
                        style: AppTypography.titleMd
                            .copyWith(color: AppColors.onDark)),
                    const SizedBox(height: 2),
                    Text(
                      contact.relationship != null &&
                              contact.relationship!.isNotEmpty
                          ? '${contact.relationship} · ${contact.phone}'
                          : contact.phone,
                      style: AppTypography.bodySm
                          .copyWith(color: AppColors.onDarkMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _ActionPill(
                icon: Icons.phone_rounded,
                label: 'Llamar',
                onTap: onCall,
              ),
              _ActionPill(
                icon: Icons.chat_bubble_outline_rounded,
                label: 'WhatsApp',
                onTap: onWhatsApp,
                highlight: true,
              ),
              _ActionPill(
                icon: Icons.sms_outlined,
                label: 'SMS',
                onTap: onSms,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool highlight;

  const _ActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: highlight ? AppColors.primary : AppColors.darkCardElevated,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16, color: AppColors.onDark),
                const SizedBox(width: 6),
                Text(label,
                    style: AppTypography.labelSm
                        .copyWith(color: AppColors.onDark)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
