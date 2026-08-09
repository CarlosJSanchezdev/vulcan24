import '../../core/network/api_client.dart';
import '../models/rate_model.dart';

class RateRepository {
  final ApiClient _apiClient;
  RateRepository(this._apiClient);

  Future<List<Rate>> getRates() async {
    final response = await _apiClient.get('/rates');
    final List<dynamic> data = response.data['data'] ?? response.data;
    return data.map((json) => Rate.fromJson(json)).toList();
  }

  Future<Rate> createRate(Map<String, dynamic> data) async {
    final response = await _apiClient.post('/rates', data: data);
    return Rate.fromJson(response.data['data'] ?? response.data);
  }

  Future<Rate> updateRate(int id, Map<String, dynamic> data) async {
    final response = await _apiClient.put('/rates/$id', data: data);
    return Rate.fromJson(response.data['data'] ?? response.data);
  }

  Future<void> deleteRate(int id) async {
    await _apiClient.delete('/rates/$id');
  }

  Future<double> calculateRate({
    required int rateId,
    required double distanceKm,
    required double estimatedHours,
    bool isNight = false,
    bool isWeekend = false,
  }) async {
    final response = await _apiClient.post('/rates/calculate', data: {
      'rate_id': rateId,
      'distance_km': distanceKm,
      'estimated_hours': estimatedHours,
      'is_night': isNight,
      'is_weekend': isWeekend,
    });
    return double.parse(response.data['data']['total_price'].toString());
  }
}
