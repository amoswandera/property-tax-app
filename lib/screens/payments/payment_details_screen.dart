import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:property_tax_app/constants/app_constants.dart';
import 'package:property_tax_app/models/payment.dart';

class PaymentDetailsScreen extends StatelessWidget {
  final Payment payment;
  
  const PaymentDetailsScreen({
    Key? key,
    required this.payment,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('Payment Details'),
        actions: [
          IconButton(
            icon: const Icon(Icons.print_outlined),
            onPressed: () {
              // TODO: Implement print receipt
              _showPrintOptions(context);
            },
          ),
          IconButton(
            icon: const Icon(Icons.share_outlined),
            onPressed: () {
              // TODO: Implement share receipt
              _shareReceipt(context);
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Card
            Card(
              elevation: 0,
              color: _getStatusColor(payment.status).withOpacity(0.1),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12.0),
                side: BorderSide(
                  color: _getStatusColor(payment.status).withOpacity(0.3),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    // Status and Amount
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Status
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12.0,
                            vertical: 6.0,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20.0),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.05),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Text(
                            payment.status.toString().split('.').last,
                            style: TextStyle(
                              color: _getStatusColor(payment.status),
                              fontWeight: FontWeight.bold,
                              fontSize: 12.0,
                            ),
                          ),
                        ),
                        
                        // Amount
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text(
                              'Amount Paid',
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12.0,
                              ),
                            ),
                            const SizedBox(height: 4.0),
                            Text(
                              '\$${payment.amount.toStringAsFixed(2)}',
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: _getStatusColor(payment.status),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    
                    const SizedBox(height: 16.0),
                    
                    // Payment Method
                    Row(
                      children: [
                        _buildInfoItem(
                          icon: _getPaymentIcon(payment.paymentType),
                          label: 'Payment Method',
                          value: payment.paymentType.toString().split('.').last,
                        ),
                        const SizedBox(width: 24.0),
                        _buildInfoItem(
                          icon: Icons.receipt_outlined,
                          label: 'Receipt #',
                          value: payment.receiptNumber,
                        ),
                      ],
                    ),
                    
                    // Promise date for promise payments
                    if (payment.paymentType == PaymentType.promise && payment.promiseDate != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12.0),
                        child: _buildInfoItem(
                          icon: Icons.event_available,
                          label: 'Promise Date',
                          value: DateFormat('MMM d, y').format(payment.promiseDate!),
                          valueColor: Colors.orange,
                        ),
                      ),
                      
                    // Refuse reason for refused payments
                    if (payment.paymentType == PaymentType.refuse && payment.refuseReason != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12.0),
                        child: _buildInfoItem(
                          icon: Icons.info_outline,
                          label: 'Reason',
                          value: payment.refuseReason!,
                          valueColor: Colors.red,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            
            const SizedBox(height: 24.0),
            
            // Taxpayer Information
            Text(
              'Taxpayer Information',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12.0),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    _buildDetailRow(
                      'Name',
                      payment.taxpayerName,
                      icon: Icons.person_outline,
                    ),
                    const Divider(height: 24.0),
                    _buildDetailRow(
                      'Property Number',
                      payment.propertyNumber ?? 'N/A',
                      icon: Icons.home_outlined,
                    ),
                    if (payment.taxpayerPhone != null) ...[
                      const Divider(height: 24.0),
                      _buildDetailRow(
                        'Phone',
                        payment.taxpayerPhone!,
                        icon: Icons.phone_outlined,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            
            const SizedBox(height: 24.0),
            
            // Payment Details
            Text(
              'Payment Details',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12.0),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    _buildDetailRow(
                      'Payment Date',
                      DateFormat('MMM d, y • h:mm a').format(payment.paymentDate),
                      icon: Icons.calendar_today_outlined,
                    ),
                    const Divider(height: 24.0),
                    _buildDetailRow(
                      'Collected By',
                      payment.collectedBy ?? 'N/A',
                      icon: Icons.person_outline,
                    ),
                    if (payment.collectedAt != null) ...[
                      const Divider(height: 24.0),
                      _buildDetailRow(
                        'Collected At',
                        DateFormat('MMM d, y • h:mm a').format(payment.collectedAt!),
                        icon: Icons.access_time_outlined,
                      ),
                    ],
                    if (payment.notes?.isNotEmpty ?? false) ...[
                      const Divider(height: 24.0),
                      _buildDetailRow(
                        'Notes',
                        payment.notes!,
                        icon: Icons.notes_outlined,
                        isMultiline: true,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            
            const SizedBox(height: 24.0),
            
            // Receipt Actions
            if (payment.status == PaymentStatus.completed)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ElevatedButton.icon(
                    onPressed: () {
                      // TODO: Implement reprint receipt
                      _printReceipt();
                    },
                    icon: const Icon(Icons.print_outlined),
                    label: const Text('Print Receipt'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16.0),
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.primaryColor,
                      side: const BorderSide(color: AppColors.primaryColor),
                    ),
                  ),
                  const SizedBox(height: 12.0),
                  OutlinedButton.icon(
                    onPressed: () {
                      // TODO: Implement send receipt via email
                      _sendReceiptByEmail();
                    },
                    icon: const Icon(Icons.email_outlined),
                    label: const Text('Email Receipt'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16.0),
                      side: const BorderSide(color: AppColors.primaryColor),
                    ),
                  ),
                ],
              ),
              
            // For pending payments, show reminder button
            if (payment.status == PaymentStatus.pending && 
                payment.paymentType == PaymentType.promise)
              ElevatedButton.icon(
                onPressed: () {
                  // TODO: Implement send reminder
                  _sendReminder();
                },
                icon: const Icon(Icons.notifications_active_outlined),
                label: const Text('Send Reminder'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16.0),
                  backgroundColor: Colors.orange[50],
                  foregroundColor: Colors.orange[800],
                ),
              ),
              
            // For failed payments, show retry button
            if (payment.status == PaymentStatus.failed)
              ElevatedButton.icon(
                onPressed: () {
                  // Retry payment
                  _retryPayment();
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Retry Payment'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16.0),
                  backgroundColor: Colors.red[50],
                  foregroundColor: Colors.red[800],
                ),
              ),
              
            const SizedBox(height: 24.0),
            
            // Delete button (admin only)
            if (payment.status != PaymentStatus.completed)
              TextButton.icon(
                onPressed: () {
                  _confirmDeletePayment(context);
                },
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                label: const Text(
                  'Delete Payment Record',
                  style: TextStyle(color: Colors.red),
                ),
              ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildInfoItem({
    required IconData icon,
    required String label,
    required String value,
    Color? valueColor,
  }) {
    return Row(
      children: [
        Icon(icon, size: 20.0, color: AppColors.textSecondary),
        const SizedBox(width: 8.0),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 12.0,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 2.0),
            Text(
              value,
              style: TextStyle(
                fontSize: 14.0,
                fontWeight: FontWeight.w500,
                color: valueColor ?? AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ],
    );
  }
  
  Widget _buildDetailRow(
    String label,
    String value, {
    required IconData icon,
    bool isMultiline = false,
  }) {
    return Row(
      crossAxisAlignment: isMultiline ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Icon(icon, size: 20.0, color: AppColors.textSecondary),
        const SizedBox(width: 12.0),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12.0,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 4.0),
              isMultiline
                  ? Text(
                      value,
                      style: const TextStyle(fontSize: 14.0),
                    )
                  : Text(
                      value,
                      style: const TextStyle(
                        fontSize: 14.0,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
            ],
          ),
        ),
        if (!isMultiline)
          const Icon(Icons.chevron_right, color: AppColors.textSecondary),
      ],
    );
  }
  
  Color _getStatusColor(PaymentStatus status) {
    switch (status) {
      case PaymentStatus.completed:
        return Colors.green;
      case PaymentStatus.pending:
        return Colors.orange;
      case PaymentStatus.failed:
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
  
  IconData _getPaymentIcon(PaymentType type) {
    switch (type) {
      case PaymentType.cash:
        return Icons.money;
      case PaymentType.bankTransfer:
        return Icons.account_balance;
      case PaymentType.creditCard:
        return Icons.credit_card;
      case PaymentType.mobileMoney:
        return Icons.phone_android;
      case PaymentType.promise:
        return Icons.schedule;
      case PaymentType.refuse:
        return Icons.do_not_disturb_on;
      default:
        return Icons.payment;
    }
  }
  
  // Action Methods
  void _showPrintOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.0)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Print Receipt',
              style: TextStyle(
                fontSize: 18.0,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16.0),
            ListTile(
              leading: const Icon(Icons.print_outlined, color: AppColors.primaryColor),
              title: const Text('Print via Bluetooth'),
              subtitle: const Text('Connect to a Bluetooth printer'),
              onTap: () {
                Navigator.pop(context);
                _printViaBluetooth();
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined, color: AppColors.primaryColor),
              title: const Text('Save as PDF'),
              subtitle: const Text('Save receipt as PDF file'),
              onTap: () {
                Navigator.pop(context);
                _saveAsPdf();
              },
            ),
          ],
        ),
      ),
    );
  }
  
  Future<void> _printReceipt() async {
    // TODO: Implement print receipt logic
    print('Printing receipt: ${payment.receiptNumber}');
  }
  
  Future<void> _printViaBluetooth() async {
    // TODO: Implement Bluetooth printing logic
    print('Printing via Bluetooth: ${payment.receiptNumber}');
  }
  
  Future<void> _saveAsPdf() async {
    // TODO: Implement PDF generation and saving
    print('Saving as PDF: ${payment.receiptNumber}');
  }
  
  Future<void> _shareReceipt(BuildContext context) async {
    // TODO: Implement share receipt logic
    print('Sharing receipt: ${payment.receiptNumber}');
  }
  
  Future<void> _sendReceiptByEmail() async {
    // TODO: Implement email sending logic
    print('Sending receipt by email: ${payment.receiptNumber}');
  }
  
  Future<void> _sendReminder() async {
    // TODO: Implement send reminder logic
    print('Sending reminder for payment: ${payment.receiptNumber}');
  }
  
  Future<void> _retryPayment() async {
    // TODO: Implement retry payment logic
    print('Retrying payment: ${payment.receiptNumber}');
  }
  
  Future<void> _confirmDeletePayment(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Payment?'),
        content: const Text('Are you sure you want to delete this payment record? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('CANCEL'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
              foregroundColor: Colors.red,
            ),
            child: const Text('DELETE'),
          ),
        ],
      ),
    );
    
    if (confirmed == true) {
      // TODO: Implement delete payment logic
      print('Deleting payment: ${payment.id}');
      if (context.mounted) {
        Navigator.pop(context, true); // Return true to indicate deletion
      }
    }
  }
}
