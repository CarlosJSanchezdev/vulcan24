import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../providers/service_provider.dart';
import '../../providers/auth_provider.dart';
import '../../../data/models/payment_model.dart';
import '../../../core/network/api_exception.dart';
import '../../themes/app_theme.dart';

class PaymentScreen extends ConsumerStatefulWidget {
  final int requestId;

  const PaymentScreen({super.key, required this.requestId});

  @override
  ConsumerState<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends ConsumerState<PaymentScreen> {
  String _selectedMethod = Payment.methodCreditCard;
  bool _isProcessing = false;

  @override
  Widget build(BuildContext context) {
    final requestsAsync = ref.watch(serviceRequestsProvider);
    final currencyFormat = NumberFormat.currency(symbol: '\$');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Realizar Pago'),
      ),
      body: requestsAsync.when(
        data: (requests) {
          final request = requests.firstWhere(
            (r) => r.id == widget.requestId,
            orElse: () => throw Exception('Solicitud no encontrada'),
          );

          if (request.payment != null) {
            return _buildPaymentStatus(request.payment!);
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Resumen del servicio',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _SummaryRow(
                          label: 'Servicio',
                          value: request.service?.name ?? '-',
                        ),
                        _SummaryRow(
                          label: 'Vehículo',
                          value: request.vehicle?.displayName ?? '-',
                        ),
                        _SummaryRow(
                          label: 'Técnico',
                          value: request.technician?.user?.name ?? '-',
                        ),
                        const Divider(height: 24),
                        _SummaryRow(
                          label: 'Precio del servicio',
                          value: currencyFormat.format(request.service?.basePrice ?? 0),
                        ),
                        if (request.totalPrice != null && request.totalPrice! > (request.service?.basePrice ?? 0))
                          _SummaryRow(
                            label: 'Materiales adicionales',
                            value: currencyFormat.format(
                              request.totalPrice! - (request.service?.basePrice ?? 0),
                            ),
                          ),
                        const Divider(height: 24),
                        _SummaryRow(
                          label: 'Total a pagar',
                          value: currencyFormat.format(request.totalPrice ?? request.service?.basePrice ?? 0),
                          isBold: true,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Método de pago',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                _PaymentMethodCard(
                  icon: Icons.account_balance,
                  title: 'PSE',
                  subtitle: 'Pago con banco',
                  value: Payment.methodPse,
                  groupValue: _selectedMethod,
                  onChanged: (v) => setState(() => _selectedMethod = v!),
                ),
                _PaymentMethodCard(
                  icon: Icons.credit_card,
                  title: 'Tarjeta de Crédito',
                  subtitle: 'Visa, Mastercard, American Express',
                  value: Payment.methodCreditCard,
                  groupValue: _selectedMethod,
                  onChanged: (v) => setState(() => _selectedMethod = v!),
                ),
                _PaymentMethodCard(
                  icon: Icons.credit_card,
                  title: 'Tarjeta de Débito',
                  subtitle: 'Visa Débito, Mastercard Débito',
                  value: Payment.methodDebitCard,
                  groupValue: _selectedMethod,
                  onChanged: (v) => setState(() => _selectedMethod = v!),
                ),
                _PaymentMethodCard(
                  icon: Icons.phone_android,
                  title: 'Nequi',
                  subtitle: 'Pago desde app Nequi',
                  value: Payment.methodNequi,
                  groupValue: _selectedMethod,
                  onChanged: (v) => setState(() => _selectedMethod = v!),
                ),
                _PaymentMethodCard(
                  icon: Icons.phone_android,
                  title: 'Daviplata',
                  subtitle: 'Pago desde app Daviplata',
                  value: Payment.methodDaviplata,
                  groupValue: _selectedMethod,
                  onChanged: (v) => setState(() => _selectedMethod = v!),
                ),
                _PaymentMethodCard(
                  icon: Icons.money,
                  title: 'Efectivo',
                  subtitle: 'Pago en efectivo al técnico',
                  value: Payment.methodCash,
                  groupValue: _selectedMethod,
                  onChanged: (v) => setState(() => _selectedMethod = v!),
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _isProcessing ? null : () => _processPayment(request.totalPrice ?? 0),
                    child: _isProcessing
                        ? const CircularProgressIndicator(color: Colors.white)
                        : Text(
                            'Pagar ${currencyFormat.format(request.totalPrice ?? request.service?.basePrice ?? 0)}',
                            style: const TextStyle(fontSize: 16),
                          ),
                  ),
                ),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, s) => Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.cloud_off_rounded, size: 48, color: AppColors.textSecondary),
              const SizedBox(height: 8),
              const Text(
                'No pudimos cargar la información del pago',
                style: TextStyle(fontWeight: FontWeight.w600),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                e is ApiException ? e.message : 'Verifica tu conexión',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPaymentStatus(Payment payment) {
    final currencyFormat = NumberFormat.currency(symbol: '\$');

    Color statusColor;
    IconData statusIcon;
    String statusText;

    switch (payment.status) {
      case 'completed':
        statusColor = AppColors.success;
        statusIcon = Icons.check_circle;
        statusText = 'Pago completado';
        break;
      case 'pending':
        statusColor = AppColors.warning;
        statusIcon = Icons.schedule;
        statusText = 'Pago pendiente';
        break;
      case 'failed':
        statusColor = AppColors.danger;
        statusIcon = Icons.error;
        statusText = 'Pago fallido';
        break;
      case 'refunded':
        statusColor = AppColors.purple;
        statusIcon = Icons.replay;
        statusText = 'Pago reembolsado';
        break;
      default:
        statusColor = AppColors.textSecondary;
        statusIcon = Icons.help;
        statusText = payment.status;
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(statusIcon, size: 80, color: statusColor),
            const SizedBox(height: 24),
            Text(
              statusText,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: statusColor,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Monto: ${currencyFormat.format(payment.amount)}',
              style: const TextStyle(fontSize: 18),
            ),
            if (payment.transactionId != null) ...[
              const SizedBox(height: 8),
              Text(
                'Transacción: ${payment.transactionId}',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ],
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Volver'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _processPayment(double amount) async {
    setState(() => _isProcessing = true);

    try {
      final paymentRepo = ref.read(paymentRepositoryProvider);
      final result = await paymentRepo.createPayment(
        serviceRequestId: widget.requestId,
        method: _selectedMethod,
      );

      final paymentLink = result['payment_link'] as String?;

      if (paymentLink != null && paymentLink.isNotEmpty) {
        final uri = Uri.parse(paymentLink);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('No se pudo abrir la pasarela de pago'),
                backgroundColor: AppColors.danger,
              ),
            );
          }
        }
      }

      ref.invalidate(serviceRequestsProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Redirigiendo a pasarela de pago...'),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is ApiException ? e.message : 'No se pudo iniciar el pago',
            ),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isBold;

  const _SummaryRow({
    required this.label,
    required this.value,
    this.isBold = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              fontSize: isBold ? 16 : 14,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
              fontSize: isBold ? 18 : 14,
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentMethodCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String value;
  final String groupValue;
  final ValueChanged<String?> onChanged;

  const _PaymentMethodCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.groupValue,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: RadioListTile<String>(
        value: value,
        groupValue: groupValue,
        onChanged: onChanged,
        title: Row(
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
