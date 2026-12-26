import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/network/api_exception.dart';
import '../providers/auth_provider.dart';
import '../themes/app_theme.dart';

/// Hoja de acciones rápidas del técnico, abierta desde el botón central de la
/// barra inferior: disponibilidad y actualización de ubicación.
Future<void> showTechnicianQuickSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: AppColors.card,
    builder: (_) => const _TechnicianQuickSheet(),
  );
}

class _TechnicianQuickSheet extends ConsumerStatefulWidget {
  const _TechnicianQuickSheet();

  @override
  ConsumerState<_TechnicianQuickSheet> createState() =>
      _TechnicianQuickSheetState();
}

class _TechnicianQuickSheetState extends ConsumerState<_TechnicianQuickSheet> {
  bool _availability = false;
  bool _toggling = false;
  bool _locating = false;
  String? _status;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _availability =
        ref.read(authStateProvider).user?.technicianAvailability ?? false;
  }

  void _message(String text, {bool error = false}) {
    if (!mounted) return;
    setState(() {
      _status = text;
      _isError = error;
    });
  }

  Future<void> _toggleAvailability(bool value) async {
    setState(() {
      _toggling = true;
      _status = null;
    });
    try {
      final techId = ref.read(authStateProvider).user?.technicianId;
      if (techId == null) {
        _message('No se encontró perfil de técnico', error: true);
        return;
      }
      await ref.read(technicianRepositoryProvider).updateStatus(techId, value);
      if (mounted) setState(() => _availability = value);
      await ref.read(authStateProvider.notifier).refreshUser();
      _message(value
          ? 'Disponibilidad activada'
          : 'Disponibilidad desactivada');
    } catch (e) {
      _message(
        e is ApiException ? e.message : 'No se pudo cambiar la disponibilidad',
        error: true,
      );
    } finally {
      if (mounted) setState(() => _toggling = false);
    }
  }

  Future<void> _updateLocation() async {
    setState(() {
      _locating = true;
      _status = null;
    });
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _message('Permiso de ubicación denegado', error: true);
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      final techId = ref.read(authStateProvider).user?.technicianId;
      if (techId == null) {
        _message('No se encontró perfil de técnico', error: true);
        return;
      }
      await ref.read(technicianRepositoryProvider).updateLocation(
            techId,
            position.latitude,
            position.longitude,
          );
      _message('Ubicación actualizada');
    } catch (e) {
      _message(
        e is ApiException ? e.message : 'No se pudo actualizar la ubicación',
        error: true,
      );
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _toggling || _locating;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Acciones rápidas', style: AppTypography.title),
            const SizedBox(height: 4),
            const Text(
              'Tu ubicación y disponibilidad se usan para asignarte solicitudes cercanas.',
              style: AppTypography.body,
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Disponible para solicitudes'),
              value: _availability,
              onChanged: busy ? null : (v) => _toggleAvailability(v),
            ),
            const SizedBox(height: 4),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: busy ? null : _updateLocation,
                icon: _locating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location_rounded),
                label: Text(
                  _locating ? 'Actualizando...' : 'Actualizar ubicación',
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
              ),
            ),
            if (_status != null) ...[
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Row(
                  children: [
                    Icon(
                      _isError
                          ? Icons.error_outline_rounded
                          : Icons.check_circle_outline_rounded,
                      size: 18,
                      color: _isError ? AppColors.danger : AppColors.success,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _status!,
                        style: TextStyle(
                          fontSize: 13,
                          color: _isError
                              ? AppColors.danger
                              : AppColors.successDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
