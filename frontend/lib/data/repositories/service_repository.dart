import '../../core/network/api_client.dart';
import '../models/service_model.dart';

class ServiceRepository {
  final ApiClient _apiClient;

  ServiceRepository(this._apiClient);

  Future<List<Service>> getServices() async {
    final response = await _apiClient.get('/services');
    final List<dynamic> data = response.data['data'] ?? response.data;
    return data.map((json) => Service.fromJson(json)).toList();
  }

  Future<Service> getService(int id) async {
    final response = await _apiClient.get('/services/$id');
    return Service.fromJson(response.data['data'] ?? response.data);
  }

  Future<Service> createService({
    required String name,
    String? description,
    required double basePrice,
    int durationMinutes = 30,
    bool isActive = true,
  }) async {
    final response = await _apiClient.post('/services', data: {
      'name': name,
      'description': description,
      'base_price': basePrice,
      'duration_minutes': durationMinutes,
      'is_active': isActive,
    });
    return Service.fromJson(response.data['service']['data'] ?? response.data['service']);
  }

  Future<Service> updateService(int id, {
    String? name,
    String? description,
    double? basePrice,
    int? durationMinutes,
    bool? isActive,
  }) async {
    final data = <String, dynamic>{};
    if (name != null) data['name'] = name;
    if (description != null) data['description'] = description;
    if (basePrice != null) data['base_price'] = basePrice;
    if (durationMinutes != null) data['duration_minutes'] = durationMinutes;
    if (isActive != null) data['is_active'] = isActive;

    final response = await _apiClient.put('/services/$id', data: data);
    return Service.fromJson(response.data['service']['data'] ?? response.data['service']);
  }

  Future<void> deleteService(int id) async {
    await _apiClient.delete('/services/$id');
  }
}