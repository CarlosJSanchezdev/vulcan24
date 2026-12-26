import '../../core/network/api_client.dart';
import '../models/user_model.dart';

class AuthRepository {
  final ApiClient _apiClient;

  AuthRepository(this._apiClient);

  Future<Map<String, dynamic>> login(String email, String password) async {
    final response = await _apiClient.post('/auth/login', data: {
      'email': email,
      'password': password,
    });
    return response.data;
  }

  Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
    String? phone,
    String role = 'client',
  }) async {
    final response = await _apiClient.post('/auth/register', data: {
      'name': name,
      'email': email,
      'password': password,
      'password_confirmation': password,
      'phone': phone,
      'role': role,
    });
    return response.data;
  }

  Future<void> logout() async {
    await _apiClient.post('/auth/logout');
    await _apiClient.clearToken();
  }

  Future<User> getMe() async {
    final response = await _apiClient.get('/auth/me');
    return User.fromJson(response.data);
  }

  /// F6: perfil editable (PUT /auth/me). Solo se envían los campos indicados;
  /// `primaryVehicleId == 0` limpia la moto principal.
  Future<User> updateProfile({
    String? name,
    String? phone,
    String? password,
    String? currentPassword,
    int? primaryVehicleId,
  }) async {
    final response = await _apiClient.put('/auth/me', data: {
      if (name != null) 'name': name,
      if (phone != null) 'phone': phone,
      if (password != null) 'password': password,
      if (currentPassword != null) 'current_password': currentPassword,
      if (primaryVehicleId != null) 'primary_vehicle_id': primaryVehicleId,
    });
    return User.fromJson(
        (response.data as Map<String, dynamic>)['user'] as Map<String, dynamic>);
  }

  Future<String> refreshToken() async {
    final response = await _apiClient.post('/auth/refresh');
    final newToken = response.data['token'];
    await _apiClient.setToken(newToken);
    return newToken;
  }

  Future<void> forgotPassword(String email) async {
    await _apiClient.post('/auth/forgot-password', data: {'email': email});
  }

  Future<void> updateFcmToken(String token) async {
    await _apiClient.post('/fcm/update-token', data: {'fcm_token': token});
  }

  Future<List<Map<String, dynamic>>> getUsers() async {
    final response = await _apiClient.get('/users');
    return List<Map<String, dynamic>>.from(response.data['data'] ?? []);
  }

  Future<void> updateUserRole(int userId, String role) async {
    await _apiClient.put('/users/$userId/role', data: {'role': role});
  }
}