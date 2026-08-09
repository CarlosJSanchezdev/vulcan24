import '../../core/network/api_client.dart';
import '../models/vehicle_model.dart';

class VehicleRepository {
  final ApiClient _apiClient;

  VehicleRepository(this._apiClient);

  Future<List<Vehicle>> getVehicles() async {
    final response = await _apiClient.get('/vehicles');
    final List<dynamic> data = response.data['data'] ?? response.data;
    return data.map((json) => Vehicle.fromJson(json)).toList();
  }

  Future<Vehicle> getVehicle(int id) async {
    final response = await _apiClient.get('/vehicles/$id');
    return Vehicle.fromJson(response.data['data'] ?? response.data);
  }

  Future<Vehicle> createVehicle(Vehicle vehicle) async {
    final response = await _apiClient.post('/vehicles', data: vehicle.toJson());
    return Vehicle.fromJson(response.data['vehicle']['data'] ?? response.data['vehicle']);
  }

  Future<Vehicle> updateVehicle(int id, Vehicle vehicle) async {
    final response = await _apiClient.put('/vehicles/$id', data: vehicle.toJson());
    return Vehicle.fromJson(response.data['vehicle']['data'] ?? response.data['vehicle']);
  }

  Future<void> deleteVehicle(int id) async {
    await _apiClient.delete('/vehicles/$id');
  }
}