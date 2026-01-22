import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../auth/auth_provider.dart';
import '../services/firestore_service.dart';
import '../models/payment.dart';
import '../widgets/payment_card.dart';

class PaymentHistoryScreen extends StatefulWidget {
  const PaymentHistoryScreen({super.key});

  @override
  State<PaymentHistoryScreen> createState() => _PaymentHistoryScreenState();
}

class _PaymentHistoryScreenState extends State<PaymentHistoryScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  List<Payment> _payments = [];
  bool _isLoading = true;
  String _selectedFilter = 'all'; // all, paid, promise, refuse

  @override
  void initState() {
    super.initState();
    _loadPayments();
  }

  Future<void> _loadPayments() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      List<Payment> payments;
      
      if (authProvider.isAdmin()) {
        // Admin: Get all payments or district-wide payments if assigned
        final districtId = authProvider.getDistrictId();
        if (districtId != null) {
          payments = await _firestoreService.getPaymentsByDistrict(districtId);
        } else {
          payments = await _firestoreService.getAllPayments();
        }
      } else {
        // Collector: Get payments from their district
        payments = await _firestoreService.getPaymentsForCollector(authProvider.currentUser!.uid);
      }
      
      setState(() {
        _payments = payments;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error loading payments: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  List<Payment> get _filteredPayments {
    switch (_selectedFilter) {
      case 'paid':
        return _payments.where((p) => p.paymentType.name == 'paid').toList();
      case 'promise':
        return _payments.where((p) => p.paymentType.name == 'promise').toList();
      case 'refuse':
        return _payments.where((p) => p.paymentType.name == 'refuse').toList();
      default:
        return _payments;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Filter Section
        Container(
          padding: const EdgeInsets.all(16),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                FilterChip(
                  label: const Text('All'),
                  selected: _selectedFilter == 'all',
                  onSelected: (selected) => setState(() => _selectedFilter = 'all'),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Paid'),
                  selected: _selectedFilter == 'paid',
                  onSelected: (selected) => setState(() => _selectedFilter = 'paid'),
                  backgroundColor: Colors.green.shade50,
                  selectedColor: Colors.green.shade100,
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Promise'),
                  selected: _selectedFilter == 'promise',
                  onSelected: (selected) => setState(() => _selectedFilter = 'promise'),
                  backgroundColor: Colors.orange.shade50,
                  selectedColor: Colors.orange.shade100,
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Refused'),
                  selected: _selectedFilter == 'refuse',
                  onSelected: (selected) => setState(() => _selectedFilter = 'refuse'),
                  backgroundColor: Colors.red.shade50,
                  selectedColor: Colors.red.shade100,
                ),
              ],
            ),
          ),
        ),

        // Payments List
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _filteredPayments.isEmpty
                  ? _buildEmptyState()
                  : RefreshIndicator(
                      onRefresh: _loadPayments,
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _filteredPayments.length,
                        itemBuilder: (context, index) {
                          final payment = _filteredPayments[index];
                          return PaymentCard(
                            payment: payment,
                            onTap: () => _showPaymentDetails(payment),
                          );
                        },
                      ),
                    ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    String message;
    IconData icon;
    
    switch (_selectedFilter) {
      case 'paid':
        message = 'No paid payments yet';
        icon = Icons.money_off;
        break;
      case 'promise':
        message = 'No promise payments';
        icon = Icons.pending;
        break;
      case 'refuse':
        message = 'No refused payments';
        icon = Icons.cancel;
        break;
      default:
        message = 'No payment history';
        icon = Icons.payment;
    }

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 64, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(
            message,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: Colors.grey[600],
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  void _showPaymentDetails(Payment payment) {
    showDialog(
      context: context,
      builder: (context) => PaymentDetailsDialog(payment: payment),
    );
  }
}

class PaymentDetailsDialog extends StatelessWidget {
  final Payment payment;

  const PaymentDetailsDialog({super.key, required this.payment});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Payment Details'),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildDetailRow('Transaction ID', payment.transactionId),
            _buildDetailRow('Payment Type', payment.paymentType.name.toUpperCase()),
            _buildDetailRow('Amount', '₹${payment.amount.toStringAsFixed(2)}'),
            _buildDetailRow('Payment Date', _formatDate(payment.paymentDate)),
            if (payment.promiseDate != null)
              _buildDetailRow('Promise Date', payment.promiseDate!),
            if (payment.refuseReason != null)
              _buildDetailRow('Refuse Reason', payment.refuseReason!),
            if (payment.comments != null && payment.comments!.isNotEmpty)
              _buildDetailRow('Comments', payment.comments!),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        if (payment.paymentType.name == 'paid')
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              // TODO: Implement receipt reprint
            },
            child: const Text('Reprint Receipt'),
          ),
      ],
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }
}
