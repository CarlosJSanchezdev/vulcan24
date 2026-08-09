import '../../core/network/api_client.dart';
import '../models/service_request_model.dart';

class ServiceRequestRepository {
  final ApiClient _apiClient;

  ServiceRequestRepository(this._apiClient);

  Future<List<ServiceRequest>> getRequests() async {
    final response = await _apiClient.get('/requests');
    final List<dynamic> data = response.data['data'] ?? response.data;
    return data.map((json) => ServiceRequest.fromJson(json)).toList();
  }

  Future<ServiceRequest> getRequest(int id) async {
    final response = await _apiClient.get('/requests/$id');
    return ServiceRequest.fromJson(response.data['data'] ?? response.data);
  }

  Future<ServiceRequest> createRequest({
    required int vehicleId,
    required int serviceId,
    required double latitude,
    required double longitude,
    String? notes,
    DateTime? scheduledAt,
  }) async {
    final response = await _apiClient.post('/requests', data: {
      'vehicle_id': vehicleId,
      'service_id': serviceId,
      'latitude': latitude,
      'longitude': longitude,
      'notes': notes,
      'scheduled_at': scheduledAt?.toIso8601String(),
    });
    return ServiceRequest.fromJson(response.data['request']['data'] ?? response.data['request']);
  }

  Future<ServiceRequest> updateRequest(int id, Map<String, dynamic> data) async {
    final response = await _apiClient.put('/requests/$id', data: data);
    return ServiceRequest.fromJson(response.data['request']['data'] ?? response.data['request']);
  }

  Future<ServiceRequest> acceptRequest(int id) async {
    final response = await _apiClient.post('/requests/$id/accept');
    return ServiceRequest.fromJson(response.data['request']['data'] ?? response.data['request']);
  }

  Future<void> cancelRequest(int id) async {
    await _apiClient.put('/requests/$id', data: {'status': 'cancelled'});
  }
}