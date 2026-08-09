class Payment {
  final int id;
  final int serviceRequestId;
  final String method;
  final double amount;
  final String status;
  final String? transactionId;
  final String? paymentLink;
  final String paymentGateway;
  final DateTime? createdAt;

  Payment({
    required this.id,
    required this.serviceRequestId,
    required this.method,
    required this.amount,
    required this.status,
    this.transactionId,
    this.paymentLink,
    required this.paymentGateway,
    this.createdAt,
  });

  factory Payment.fromJson(Map<String, dynamic> json) {
    return Payment(
      id: json['id'],
      serviceRequestId: json['service_request_id'],
      method: json['method'],
      amount: double.parse(json['amount'].toString()),
      status: json['status'],
      transactionId: json['transaction_id'],
      paymentLink: json['payment_link'],
      paymentGateway: json['payment_gateway'] ?? 'wompi',
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'service_request_id': serviceRequestId,
      'method': method,
      'payment_gateway': paymentGateway,
    };
  }

  static const String methodPse = 'pse';
  static const String methodDebitCard = 'debit_card';
  static const String methodCreditCard = 'credit_card';
  static const String methodNequi = 'nequi';
  static const String methodDaviplata = 'daviplata';
  static const String methodCash = 'cash';

  static const String statusPending = 'pending';
  static const String statusCompleted = 'completed';
  static const String statusFailed = 'failed';
  static const String statusRefunded = 'refunded';

  String get methodDisplayName {
    switch (method) {
      case methodPse:
        return 'PSE';
      case methodDebitCard:
        return 'Tarjeta Débito';
      case methodCreditCard:
        return 'Tarjeta Crédito';
      case methodNequi:
        return 'Nequi';
      case methodDaviplata:
        return 'Daviplata';
      case methodCash:
        return 'Efectivo';
      default:
        return method;
    }
  }
}