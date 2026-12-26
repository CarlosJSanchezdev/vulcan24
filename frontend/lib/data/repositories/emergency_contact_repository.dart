import '../../core/network/api_client.dart';
import '../models/emergency_contact_model.dart';

/// CRUD de contactos de emergencia (F6, Moto SOS).
class EmergencyContactRepository {
  final ApiClient _apiClient;

  EmergencyContactRepository(this._apiClient);

  Future<List<EmergencyContact>> getContacts() async {
    final response = await _apiClient.get('/emergency-contacts');
    final data = response.data['data'] ?? response.data;
    return (data as List)
        .map((json) => EmergencyContact.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  Future<EmergencyContact> createContact({
    required String name,
    required String phone,
    String? relationship,
  }) async {
    final response = await _apiClient.post('/emergency-contacts', data: {
      'name': name,
      'phone': phone,
      'relationship': relationship,
    });
    return EmergencyContact.fromJson(response.data['contact']);
  }

  Future<EmergencyContact> updateContact(
    int id, {
    required String name,
    required String phone,
    String? relationship,
  }) async {
    final response = await _apiClient.put('/emergency-contacts/$id', data: {
      'name': name,
      'phone': phone,
      'relationship': relationship,
    });
    return EmergencyContact.fromJson(response.data['contact']);
  }

  Future<void> deleteContact(int id) async {
    await _apiClient.delete('/emergency-contacts/$id');
  }
}
