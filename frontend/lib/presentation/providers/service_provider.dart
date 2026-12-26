import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/service_model.dart';
import '../../data/models/service_request_model.dart';
import '../../data/models/vehicle_model.dart';
import '../../data/repositories/service_request_repository.dart';
import '../../core/network/api_exception.dart';
import 'auth_provider.dart';

final servicesProvider = FutureProvider<List<Service>>((ref) async {
  final repository = ref.read(serviceRepositoryProvider);
  return repository.getServices();
});

final vehiclesProvider = FutureProvider<List<Vehicle>>((ref) async {
  final repository = ref.read(vehicleRepositoryProvider);
  return repository.getVehicles();
});

final serviceRequestsProvider = StateNotifierProvider<ServiceRequestsNotifier, AsyncValue<List<ServiceRequest>>>((ref) {
  return ServiceRequestsNotifier(ref.read(serviceRequestRepositoryProvider));
});

class ServiceRequestsNotifier extends StateNotifier<AsyncValue<List<ServiceRequest>>> {
  final ServiceRequestRepository _repository;

  ServiceRequestsNotifier(this._repository) : super(const AsyncValue.loading()) {
    loadRequests();
  }

  Future<void> loadRequests() async {
    if (state.valueOrNull != null) {
      try {
        final requests = await _repository.getRequests();
        state = AsyncValue.data(requests);
      } catch (e) {
        debugPrint('loadRequests error (keep previous data): $e');
      }
    } else {
      state = const AsyncValue.loading();
      try {
        final requests = await _repository.getRequests();
        state = AsyncValue.data(requests);
      } catch (e, st) {
        state = AsyncValue.error(e, st);
      }
    }
  }

  Future<void> refreshRequest(int id) async {
    try {
      final request = await _repository.getRequest(id);
      final currentList = state.value ?? [];
      final newList = currentList.map((r) => r.id == id ? request : r).toList();
      state = AsyncValue.data(newList);
    } catch (_) {}
  }

  Future<ServiceRequest?> acceptRequest(int id) async {
    try {
      final request = await _repository.acceptRequest(id);
      // La respuesta de `accept` NO incluye la relación `user` (el cliente) — así
      // lo hace también Laravel: `fresh()->load(['vehicle','service','technician'])`.
      // Si parcheáramos la lista con esa respuesta, la tarjeta del técnico perdería
      // el nombre del cliente (mostraría el fallback "Cliente"). Refrescamos la
      // lista completa, que sí trae `service` + `user` + `vehicle`.
      await silentRefresh();
      return request;
    } catch (_) {
      return null;
    }
  }

  Future<ServiceRequest?> createRequest({
    required int vehicleId,
    required int serviceId,
    required double latitude,
    required double longitude,
    String? notes,
  }) async {
    try {
      final request = await _repository.createRequest(
        vehicleId: vehicleId,
        serviceId: serviceId,
        latitude: latitude,
        longitude: longitude,
        notes: notes,
      );
      await loadRequests();
      return request;
    } catch (e) {
      return null;
    }
  }

  Future<bool> cancelRequest(int id) async {
    try {
      await _repository.cancelRequest(id);
      await loadRequests();
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<bool> updateStatus(int id, String status) async {
    try {
      final updated = await _repository.updateRequest(id, {'status': status});
      final currentList = state.value ?? [];
      final newList = currentList.map((r) => r.id == id ? updated : r).toList();
      state = AsyncValue.data(newList);
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Sube una evidencia fotográfica (antes/después) del servicio.
  Future<bool> uploadEvidence(int id, String type, String filePath) async {
    try {
      await _repository.uploadEvidence(id, type, filePath);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> silentRefresh() async {
    try {
      final requests = await _repository.getRequests();
      state = AsyncValue.data(requests);
    } catch (e, st) {
      debugPrint('=== silentRefresh error: $e ===');
      if (e is ApiException && e.isAuthError) {
        state = AsyncValue.error(e, st);
      }
    }
  }
}