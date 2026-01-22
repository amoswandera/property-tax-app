import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../auth/auth_provider.dart';
import '../services/firestore_service.dart';
import '../services/bluetooth_print_service.dart';
import '../services/promise_reminder_service.dart';
import '../models/taxpayer.dart';
import '../models/payment.dart';

class ProcessPaymentScreen extends StatefulWidget {
  final Taxpayer taxpayer;

  const ProcessPaymentScreen({super.key, required this.taxpayer});

  @override
  State<ProcessPaymentScreen> createState() => _ProcessPaymentScreenState();
}

class _ProcessPaymentScreenState extends State<ProcessPaymentScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final BluetoothPrintService _bluetoothService = BluetoothPrintService();
  final PromiseReminderService _reminderService = PromiseReminderService();
  
  PaymentType _selectedPaymentType = PaymentType.paid;
  final _amountController = TextEditingController();
  final _promiseDateController = TextEditingController();
  final _commentsController = TextEditingController();
  
  final List<String> _refuseReasons = [
    'Dispute amount',
    'Owner not available',
    'Unable to pay',
    'Property dispute',
    'Payment arrangement needed',
    'Other',
  ];
  
  String? _selectedRefuseReason;
  bool _isLoading = false;
  bool _isPrinting = false;

  @override
  void initState() {
    super.initState();
    _amountController.text = widget.taxpayer.remainingBalance.toStringAsFixed(2);
  }

  @override
  void dispose() {
    _amountController.dispose();
    _promiseDateController.dispose();
    _commentsController.dispose();
    _bluetoothService.dispose();
    super.dispose();
  }

  void _showPrintReceiptDialog(Payment payment) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Print Receipt'),
          content: const Text('Would you like to print a receipt via Bluetooth printer?'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                Navigator.of(context).pop(); // Go back to payment list
              },
              child: const Text('NO'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _printReceipt(payment);
              },
              child: const Text('YES'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _printReceipt(Payment payment) async {
    setState(() {
      _isPrinting = true;
    });

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      
      // Initialize Bluetooth service if not already done
      await _bluetoothService.initialize();
      
      // Check if connected to a printer
      if (!_bluetoothService.isConnected) {
        // Navigate to Bluetooth printer selection
        final printerConnected = await Navigator.pushNamed<bool>(
          context,
          '/bluetooth-printer',
        );
        
        if (printerConnected != true) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('No printer connected. Receipt not printed.'),
                backgroundColor: Colors.orange,
              ),
            );
          }
          Navigator.pop(context);
          return;
        }
      }

      // Get collector user details
      final collector = authProvider.userData;
      if (collector == null) {
        throw Exception('Collector information not available');
      }

      // Print the receipt
      final success = await _bluetoothService.printReceipt(
        payment: payment,
        taxpayer: widget.taxpayer,
        collector: collector,
      );

      if (mounted) {
        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Receipt printed successfully!'),
              backgroundColor: Colors.green,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Failed to print receipt'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error printing receipt: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() {
        _isPrinting = false;
      });
      Navigator.pop(context); // Go back to payment list
    }
  }

  Future<void> _processPayment() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      
      final payment = Payment(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        taxpayerId: widget.taxpayer.id,
        collectorId: authProvider.currentUser!.uid,
        paymentType: _selectedPaymentType,
        amount: _selectedPaymentType == PaymentType.paid 
            ? double.parse(_amountController.text)
            : 0.0,
        paymentDate: DateTime.now(),
        promiseDate: _selectedPaymentType == PaymentType.promise 
            ? _promiseDateController.text 
            : null,
        refuseReason: _selectedPaymentType == PaymentType.refuse 
            ? _selectedRefuseReason 
            : null,
        comments: _commentsController.text.trim().isEmpty 
            ? null 
            : _commentsController.text.trim(),
        transactionId: 'TXN${DateTime.now().millisecondsSinceEpoch}',
        receiptUrl: '', // Will be generated after payment
        createdAt: DateTime.now(),
      );

      await _firestoreService.createPayment(payment);

      // Schedule promise reminder if payment type is promise
      if (_selectedPaymentType == PaymentType.promise) {
        await _reminderService.schedulePromiseReminder(payment, widget.taxpayer);
      }

      // Update taxpayer's paid amount if payment was made
      if (_selectedPaymentType == PaymentType.paid) {
        final updatedTaxpayer = Taxpayer(
          id: widget.taxpayer.id,
          ownerName: widget.taxpayer.ownerName,
          propertyNumber: widget.taxpayer.propertyNumber,
          address: widget.taxpayer.address,
          mobileNumber: widget.taxpayer.mobileNumber,
          districtId: widget.taxpayer.districtId,
          outstandingTaxAmount: widget.taxpayer.outstandingTaxAmount,
          totalPaid: widget.taxpayer.totalPaid + double.parse(_amountController.text),
          createdAt: widget.taxpayer.createdAt,
          lastUpdated: DateTime.now(),
          createdBy: widget.taxpayer.createdBy,
        );
        await _firestoreService.updateTaxpayer(updatedTaxpayer);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Payment processed successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        
        // Offer to print receipt if payment was successful
        if (_selectedPaymentType == PaymentType.paid) {
          _showPrintReceiptDialog(payment);
        } else {
          Navigator.pop(context);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error processing payment: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Process Payment'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Taxpayer Information Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Taxpayer Information',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildInfoRow('Name', widget.taxpayer.ownerName),
                    _buildInfoRow('Property', widget.taxpayer.propertyNumber),
                    _buildInfoRow('Mobile', widget.taxpayer.mobileNumber),
                    const Divider(),
                    _buildInfoRow(
                      'Outstanding Tax',
                      '₹${widget.taxpayer.outstandingTaxAmount.toStringAsFixed(2)}',
                    ),
                    _buildInfoRow(
                      'Already Paid',
                      '₹${widget.taxpayer.totalPaid.toStringAsFixed(2)}',
                    ),
                    _buildInfoRow(
                      'Remaining Balance',
                      '₹${widget.taxpayer.remainingBalance.toStringAsFixed(2)}',
                      valueColor: widget.taxpayer.remainingBalance > 0 
                          ? Colors.red 
                          : Colors.green,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Payment Type Selection
            Text(
              'Payment Type',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            
            Column(
              children: PaymentType.values.map((type) {
                return RadioListTile<PaymentType>(
                  title: Text(_getPaymentTypeTitle(type)),
                  subtitle: Text(_getPaymentTypeDescription(type)),
                  value: type,
                  groupValue: _selectedPaymentType,
                  onChanged: (value) {
                    setState(() {
                      _selectedPaymentType = value!;
                    });
                  },
                  activeColor: _getPaymentTypeColor(type),
                );
              }).toList(),
            ),
            const SizedBox(height: 24),

            // Payment Type Specific Fields
            _buildPaymentTypeFields(),
            const SizedBox(height: 32),

            // Process Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _processPayment,
                child: _isLoading
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          ),
                          SizedBox(width: 16),
                          Text('Processing...'),
                        ],
                      )
                    : Text('Process ${_getPaymentTypeTitle(_selectedPaymentType)}'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Colors.grey[600],
            ),
          ),
          Text(
            value,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w500,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentTypeFields() {
    switch (_selectedPaymentType) {
      case PaymentType.paid:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Payment Details',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Amount Paid (₹)',
                prefixIcon: Icon(Icons.currency_rupee),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter amount';
                }
                if (double.tryParse(value) == null || double.parse(value) <= 0) {
                  return 'Please enter a valid amount';
                }
                if (double.parse(value) > widget.taxpayer.remainingBalance) {
                  return 'Amount cannot exceed remaining balance';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _commentsController,
              decoration: const InputDecoration(
                labelText: 'Comments (Optional)',
                prefixIcon: Icon(Icons.comment),
              ),
              maxLines: 2,
            ),
          ],
        );

      case PaymentType.promise:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Promise Details',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _promiseDateController,
              readOnly: true,
              decoration: const InputDecoration(
                labelText: 'Promise Date',
                prefixIcon: Icon(Icons.calendar_today),
                suffixIcon: Icon(Icons.arrow_drop_down),
              ),
              onTap: () => _selectPromiseDate(),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _commentsController,
              decoration: const InputDecoration(
                labelText: 'Comments (Optional)',
                prefixIcon: Icon(Icons.comment),
              ),
              maxLines: 3,
            ),
          ],
        );

      case PaymentType.refuse:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Refuse Details',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _selectedRefuseReason,
              decoration: const InputDecoration(
                labelText: 'Reason for Refusal',
                prefixIcon: Icon(Icons.cancel),
              ),
              items: _refuseReasons.map((reason) {
                return DropdownMenuItem(
                  value: reason,
                  child: Text(reason),
                );
              }).toList(),
              onChanged: (value) {
                setState(() {
                  _selectedRefuseReason = value;
                });
              },
              validator: (value) {
                if (value == null) {
                  return 'Please select a reason';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _commentsController,
              decoration: const InputDecoration(
                labelText: 'Additional Comments (Optional)',
                prefixIcon: Icon(Icons.comment),
              ),
              maxLines: 3,
            ),
          ],
        );

      default:
        return const SizedBox.shrink();
    }
  }

  Future<void> _selectPromiseDate() async {
    DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 7)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );

    if (pickedDate != null) {
      setState(() {
        _promiseDateController.text = '${pickedDate.day}/${pickedDate.month}/${pickedDate.year}';
      });
    }
  }

  String _getPaymentTypeTitle(PaymentType type) {
    switch (type) {
      case PaymentType.paid:
        return 'Paid';
      case PaymentType.promise:
        return 'Promise to Pay';
      case PaymentType.refuse:
        return 'Refuse';
    }
  }

  String _getPaymentTypeDescription(PaymentType type) {
    switch (type) {
      case PaymentType.paid:
        return 'Taxpayer made a payment';
      case PaymentType.promise:
        return 'Taxpayer promised to pay later';
      case PaymentType.refuse:
        return 'Taxpayer refused to pay';
    }
  }

  Color _getPaymentTypeColor(PaymentType type) {
    switch (type) {
      case PaymentType.paid:
        return Colors.green;
      case PaymentType.promise:
        return Colors.orange;
      case PaymentType.refuse:
        return Colors.red;
    }
  }
}
