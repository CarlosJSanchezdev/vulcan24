import '../../core/network/api_client.dart';
import '../models/payment_model.dart';

class PaymentRepository {
  final ApiClient _apiClient;

  PaymentRepository(this._apiClient);

  Future<Map<String, dynamic>> createPayment({
    required int serviceRequestId,
    required String method,
    String paymentGateway = 'wompi',
  }) async {
    final response = await _apiClient.post('/payments', data: {
      'service_request_id': serviceRequestId,
      'method': method,
      'payment_gateway': paymentGateway,
    });
    final payment = Payment.fromJson(response.data['payment']['data'] ?? response.data['payment']);
    return {
      'payment': payment,
      'payment_link': response.data['payment_link'] ?? payment.paymentLink,
    };
  }

  Future<Payment> getPayment(int id) async {
    final response = await _apiClient.get('/payments/$id');
    return Payment.fromJson(response.data['data'] ?? response.data);
  }
}
