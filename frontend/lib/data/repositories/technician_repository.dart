import '../../core/network/api_client.dart';
import '../models/technician_model.dart';

class TechnicianRepository {
  final ApiClient _apiClient;

  TechnicianRepository(this._apiClient);

  Future<List<Technician>> getTechnicians() async {
    final response = await _apiClient.get('/technicians');
    final List<dynamic> data = response.data['data'] ?? response.data;
    return data.map((json) => Technician.fromJson(json)).toList();
  }

  Future<Technician> getTechnician(int id) async {
    final response = await _apiClient.get('/technicians/$id');
    return Technician.fromJson(response.data['data'] ?? response.data);
  }

  Future<List<Technician>> getNearbyTechnicians({
    required double latitude,
    required double longitude,
    double radius = 50,
  }) async {
    final response = await _apiClient.get('/technicians/nearby', queryParameters: {
      'latitude': latitude,
      'longitude': longitude,
      'radius': radius,
    });
    final List<dynamic> data = response.data['data'] ?? response.data;
    return data.map((json) => Technician.fromJson(json)).toList();
  }

  Future<void> updateLocation(int technicianId, double latitude, double longitude) async {
    await _apiClient.put('/technicians/$technicianId/location', data: {
      'latitude': latitude,
      'longitude': longitude,
    });
  }

  Future<void> updateStatus(int technicianId, bool availability) async {
    await _apiClient.put('/technicians/$technicianId/status', data: {
      'availability': availability,
    });
  }
}