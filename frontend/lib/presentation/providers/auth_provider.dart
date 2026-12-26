import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_client.dart';
import '../../core/services/notification_service.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/vehicle_repository.dart';
import '../../data/repositories/service_repository.dart';
import '../../data/repositories/service_request_repository.dart';
import '../../data/repositories/technician_repository.dart';
import '../../data/repositories/payment_repository.dart';
import '../../data/repositories/emergency_contact_repository.dart';
import '../../data/repositories/sos_repository.dart';
import '../../data/models/user_model.dart';

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient());

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.read(apiClientProvider));
});

final vehicleRepositoryProvider = Provider<VehicleRepository>((ref) {
  return VehicleRepository(ref.read(apiClientProvider));
});

final serviceRepositoryProvider = Provider<ServiceRepository>((ref) {
  return ServiceRepository(ref.read(apiClientProvider));
});

final serviceRequestRepositoryProvider = Provider<ServiceRequestRepository>((ref) {
  return ServiceRequestRepository(ref.read(apiClientProvider));
});

final technicianRepositoryProvider = Provider<TechnicianRepository>((ref) {
  return TechnicianRepository(ref.read(apiClientProvider));
});

final paymentRepositoryProvider = Provider<PaymentRepository>((ref) {
  return PaymentRepository(ref.read(apiClientProvider));
});

final emergencyContactRepositoryProvider =
    Provider<EmergencyContactRepository>((ref) {
  return EmergencyContactRepository(ref.read(apiClientProvider));
});

final sosRepositoryProvider = Provider<SosRepository>((ref) {
  return SosRepository(ref.read(apiClientProvider));
});

final authStateProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final notificationService = ref.read(notificationServiceProvider);
  return AuthNotifier(
    ref.read(authRepositoryProvider), 
    ref.read(apiClientProvider),
    notificationService,
  );
});

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService();
});

class AuthState {
  final User? user;
  final bool isLoading;
  final bool isAuthenticated;
  final String? error;

  AuthState({
    this.user,
    this.isLoading = false,
    this.isAuthenticated = false,
    this.error,
  });

  AuthState copyWith({
    User? user,
    bool? isLoading,
    bool? isAuthenticated,
    String? error,
  }) {
    return AuthState(
      user: user ?? this.user,
      isLoading: isLoading ?? this.isLoading,
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      error: error,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final AuthRepository _authRepository;
  final ApiClient _apiClient;
  final NotificationService _notificationService;

  AuthNotifier(this._authRepository, this._apiClient, this._notificationService) : super(AuthState()) {
    _checkAuth();
    _setupFcmTokenRefresh();
  }

  void _setupFcmTokenRefresh() {
    _notificationService.onTokenRefresh.listen((token) async {
      if (token == null) return;
      try {
        await _authRepository.updateFcmToken(token);
        debugPrint('FCM token refreshed and updated');
      } catch (e) {
        debugPrint('Failed to update FCM token: $e');
      }
    });
  }

  Future<void> _registerFcmToken() async {
    try {
      final token = await _notificationService.getToken();
      if (token != null) {
        await _authRepository.updateFcmToken(token);
        debugPrint('FCM token registered: $token');
      }
    } catch (e) {
      debugPrint('Failed to register FCM token: $e');
    }
  }

  Future<void> _checkAuth() async {
    final token = await _apiClient.getToken();
    // En web la sesión vive en una cookie HttpOnly (S10): aunque no haya token
    // en memoria tras recargar, /auth/me puede autenticar con la cookie.
    if (token == null && !kIsWeb) {
      return;
    }
    try {
      final user = await _authRepository.getMe();
      state = state.copyWith(user: user, isAuthenticated: true);
    } catch (e) {
      await _apiClient.clearToken();
    }
  }

  /// Relee el usuario autenticado desde la API para mantener el estado
  /// sincronizado (p. ej. tras cambiar la disponibilidad del técnico desde la
  /// hoja de acciones rápidas de la barra inferior). No propaga errores: si la
  /// red falla se conserva el usuario actual.
  /// F6: actualiza el perfil en la API y sincroniza el usuario en memoria.
  /// Devuelve `null` si todo fue bien o un mensaje de error legible.
  Future<String?> updateProfile({
    String? name,
    String? phone,
    String? password,
    String? currentPassword,
    int? primaryVehicleId,
  }) async {
    try {
      final user = await _authRepository.updateProfile(
        name: name,
        phone: phone,
        password: password,
        currentPassword: currentPassword,
        primaryVehicleId: primaryVehicleId,
      );
      state = state.copyWith(user: user, isAuthenticated: true);
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  Future<void> refreshUser() async {
    try {
      final user = await _authRepository.getMe();
      state = state.copyWith(user: user, isAuthenticated: true);
    } catch (e) {
      debugPrint('refreshUser failed: $e');
    }
  }

  Future<bool> login(String email, String password) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final response = await _authRepository.login(email, password);
      final token = response['token'] as String;
      await _apiClient.setToken(token);
      final user = await _authRepository.getMe();
      state = state.copyWith(user: user, isAuthenticated: true, isLoading: false);
      await _registerFcmToken();
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      return false;
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
    String? phone,
    String role = 'client',
  }) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final response = await _authRepository.register(
        name: name,
        email: email,
        password: password,
        phone: phone,
        role: role,
      );
      final token = response['token'] as String;
      await _apiClient.setToken(token);
      final user = await _authRepository.getMe();
      state = state.copyWith(user: user, isAuthenticated: true, isLoading: false);
      await _registerFcmToken();
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      return false;
    }
  }

  Future<void> logout() async {
    await _authRepository.logout();
    state = AuthState();
  }
}