import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/emergency_contact_model.dart';
import '../../data/repositories/sos_repository.dart';
import 'auth_provider.dart';

/// Contactos de emergencia del usuario (F6, Moto SOS).
final emergencyContactsProvider =
    FutureProvider<List<EmergencyContact>>((ref) async {
  return ref.read(emergencyContactRepositoryProvider).getContacts();
});

/// Estado del Moto SOS: alerta activa (o null) + contactos de emergencia.
final sosStatusProvider = FutureProvider<SosStatus>((ref) async {
  return ref.read(sosRepositoryProvider).getActive();
});
