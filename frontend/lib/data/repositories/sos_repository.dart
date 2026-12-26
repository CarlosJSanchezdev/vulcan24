import '../../core/network/api_client.dart';
import '../models/emergency_contact_model.dart';
import '../models/sos_alert_model.dart';

/// Resultado de activar/consultar el Moto SOS: la alerta (o null) y los
/// contactos de emergencia que el dispositivo debe avisar.
class SosStatus {
  final SosAlert? alert;
  final List<EmergencyContact> contacts;

  SosStatus({this.alert, this.contacts = const []});
}

/// Moto SOS (F6): activar, consultar la alerta activa y finalizarla.
class SosRepository {
  final ApiClient _apiClient;

  SosRepository(this._apiClient);

  SosStatus _parse(Map<String, dynamic> data) {
    final alert = data['alert'];
    final contacts = (data['contacts'] as List? ?? [])
        .map((j) => EmergencyContact.fromJson(j as Map<String, dynamic>))
        .toList();
    return SosStatus(
      alert: alert == null
          ? null
          : SosAlert.fromJson(alert as Map<String, dynamic>),
      contacts: contacts,
    );
  }

  Future<SosStatus> getActive() async {
    final response = await _apiClient.get('/sos/active');
    return _parse(response.data as Map<String, dynamic>);
  }

  Future<SosStatus> activate({
    required double latitude,
    required double longitude,
    int? vehicleId,
    String? message,
  }) async {
    final response = await _apiClient.post('/sos', data: {
      'latitude': latitude,
      'longitude': longitude,
      if (vehicleId != null) 'vehicle_id': vehicleId,
      if (message != null && message.isNotEmpty) 'message': message,
    });
    return _parse(response.data as Map<String, dynamic>);
  }

  Future<SosAlert> resolve(int id) async {
    final response = await _apiClient.post('/sos/$id/resolve');
    return SosAlert.fromJson(
        (response.data as Map<String, dynamic>)['alert'] as Map<String, dynamic>);
  }
}
