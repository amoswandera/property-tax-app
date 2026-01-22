import 'package:flutter/material.dart';
import '../models/payment.dart';

class PaymentCard extends StatelessWidget {
  final Payment payment;
  final VoidCallback onTap;

  const PaymentCard({
    super.key,
    required this.payment,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Payment Type Icon
              CircleAvatar(
                backgroundColor: _getPaymentTypeColor().withOpacity(0.1),
                child: Icon(
                  _getPaymentTypeIcon(),
                  color: _getPaymentTypeColor(),
                  size: 20,
                ),
              ),
              const SizedBox(width: 16),
              
              // Payment Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          payment.paymentType.name.toUpperCase(),
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: _getPaymentTypeColor(),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '₹${payment.amount.toStringAsFixed(2)}',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: payment.paymentType.name == 'paid' ? Colors.green : Colors.red,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Transaction ID: ${payment.transactionId}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.grey[600],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _formatDate(payment.paymentDate),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
              
              // Arrow Icon
              Icon(Icons.arrow_forward_ios, color: Colors.grey[400], size: 16),
            ],
          ),
        ),
      ),
    );
  }

  Color _getPaymentTypeColor() {
    switch (payment.paymentType.name) {
      case 'paid':
        return Colors.green;
      case 'promise':
        return Colors.orange;
      case 'refuse':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  IconData _getPaymentTypeIcon() {
    switch (payment.paymentType.name) {
      case 'paid':
        return Icons.check_circle;
      case 'promise':
        return Icons.pending;
      case 'refuse':
        return Icons.cancel;
      default:
        return Icons.help;
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }
}
