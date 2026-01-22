import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import 'package:property_tax_app/constants/app_colors.dart';
import 'package:property_tax_app/constants/app_constants.dart';
import 'package:property_tax_app/models/payment.dart';
import 'package:property_tax_app/models/taxpayer.dart';
import 'package:property_tax_app/providers/auth_provider.dart';
import 'package:property_tax_app/services/receipt_service.dart';
import 'package:property_tax_app/widgets/custom_text_field.dart';

class RecordPaymentScreen extends StatefulWidget {
  static const String routeName = '/payments/record';
  
  final Taxpayer? taxpayer;
  
  const RecordPaymentScreen({
    Key? key,
    this.taxpayer,
  }) : super(key: key);

  @override
  State<RecordPaymentScreen> createState() => _RecordPaymentScreenState();
}

class _RecordPaymentScreenState extends State<RecordPaymentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _receiptNumberController = TextEditingController();
  final _notesController = TextEditingController();
  
  bool _isLoading = false;
  Taxpayer? _selectedTaxpayer;
  PaymentType _selectedPaymentType = PaymentType.cash;
  DateTime _paymentDate = DateTime.now();
  DateTime? _promiseDate;
  String? _refuseReason;
  
  final List<Taxpayer> _taxpayers = [];
  final List<String> _refuseReasons = [
    'Financial Hardship',
    'Dispute',
    'Payment Plan Requested',
    'Other',
  ];
  
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final _uuid = const Uuid();

  @override
  void initState() {
    super.initState();
    _selectedTaxpayer = widget.taxpayer;
    _loadTaxpayers();
    
    // Generate receipt number (format: REC-YYYYMMDD-XXXX)
    final now = DateTime.now();
    final dateStr = '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    final random = (DateTime.now().millisecondsSinceEpoch % 10000).toString().padLeft(4, '0');
    _receiptNumberController.text = 'REC-$dateStr-$random';
  }

  @override
  void dispose() {
    _amountController.dispose();
    _receiptNumberController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadTaxpayers() async {
    if (mounted) {
      setState(() => _isLoading = true);
    }
    
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final currentUser = authProvider.user;
      
      if (currentUser == null) {
        throw 'User not authenticated';
      }
      
      Query query = _firestore
          .collection('taxpayers')
          .orderBy('ownerName');
      
      // If user is a collector, only show taxpayers from their district
      if (currentUser.role == 'collector' && currentUser.districtId != null) {
        query = query.where('districtId', isEqualTo: currentUser.districtId);
      }
      
      final snapshot = await query.get();
      
      if (mounted) {
        setState(() {
          _taxpayers.clear();
          _taxpayers.addAll(
            snapshot.docs
                .map((doc) => Taxpayer.fromMap(doc.data() as Map<String, dynamic>))
                .toList(),
          );
          
          // If a taxpayer was passed in, select it
          if (widget.taxpayer != null) {
            _selectedTaxpayer = _taxpayers.firstWhere(
              (t) => t.id == widget.taxpayer!.id,
              orElse: () => _selectedTaxpayer ?? _taxpayers.first,
            );
          }
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        _showError('Error loading taxpayers: $e');
      }
    }
  }

  Future<void> _selectDate(BuildContext context, {bool isPromiseDate = false}) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: isPromiseDate ? (_promiseDate ?? DateTime.now().add(const Duration(days: 7))) : _paymentDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    
    if (picked != null) {
      setState(() {
        if (isPromiseDate) {
          _promiseDate = picked;
        } else {
          _paymentDate = picked;
        }
      });
    }
  }

  Future<void> _submitPayment() async {
    if (!_formKey.currentState!.validate()) return;
    
    if (_selectedTaxpayer == null) {
      _showError('Please select a taxpayer');
      return;
    }
    
    if (_selectedPaymentType == PaymentType.promise && _promiseDate == null) {
      _showError('Please select a promise date');
      return;
    }
    
    if (_selectedPaymentType == PaymentType.refuse && (_refuseReason?.isEmpty ?? true)) {
      _showError('Please provide a reason for refusal');
      return;
    }
    
    setState(() => _isLoading = true);
    
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final currentUser = authProvider.user;
      
      if (currentUser == null) {
        throw 'User not authenticated';
      }
      
      // Get the latest taxpayer data
      final taxpayerDoc = await _firestore
          .collection('taxpayers')
          .doc(_selectedTaxpayer!.id)
          .get();
          
      if (!taxpayerDoc.exists) {
        throw 'Taxpayer not found';
      }
      
      final taxpayer = Taxpayer.fromMap(taxpayerDoc.data()! as Map<String, dynamic>);
      final amount = double.parse(_amountController.text);
      
      // Create payment record
      final payment = Payment(
        id: _uuid.v4(),
        taxpayerId: taxpayer.id,
        amount: amount,
        paymentType: _selectedPaymentType,
        paymentDate: _paymentDate,
        promiseDate: _selectedPaymentType == PaymentType.promise 
            ? DateFormat('yyyy-MM-dd').format(_promiseDate!) 
            : null,
        refuseReason: _selectedPaymentType == PaymentType.refuse ? _refuseReason : null,
        notes: _notesController.text.isNotEmpty ? _notesController.text : null,
        status: _selectedPaymentType == PaymentType.paid ? PaymentStatus.completed 
            : _selectedPaymentType == PaymentType.promise ? PaymentStatus.pending 
            : PaymentStatus.failed,
        receiptNumber: _receiptNumberController.text,
        collectedBy: currentUser.id,
        collectedAt: DateTime.now(),
      );
      
      // Start a batch write to update both payment and taxpayer
      final batch = _firestore.batch();
      
      // Add payment to payments collection
      final paymentRef = _firestore.collection('payments').doc(payment.id);
      batch.set(paymentRef, payment.toMap());
      
      // Update taxpayer's payment information
      final taxpayerRef = _firestore.collection('taxpayers').doc(taxpayer.id);
      
      // Only update total paid if it's a completed payment
      final updatedTotalPaid = _selectedPaymentType == PaymentType.paid 
          ? (taxpayer.totalPaid ?? 0) + amount 
          : taxpayer.totalPaid ?? 0;
          
      batch.update(taxpayerRef, {
        'totalPaid': updatedTotalPaid,
        'lastUpdated': DateTime.now(),
        'lastPaymentDate': _selectedPaymentType == PaymentType.paid 
            ? DateTime.now() 
            : taxpayer.lastPaymentDate,
      });
      
      // Commit the batch
      await batch.commit();
      
      if (mounted) {
        _showSuccess('Payment recorded successfully');
        
        // Print receipt if payment is completed
        if (_selectedPaymentType == PaymentType.paid) {
          _printReceipt(payment);
        }
        
        // Navigate back with success
        Navigator.pop(context, true);
      }
    } catch (e) {
      _showError('Error recording payment: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _printReceipt(Payment payment) async {
    try {
      if (_selectedTaxpayer == null) return;
      
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final currentUser = authProvider.user;
      
      if (currentUser == null) return;
      
      // Generate and print receipt
      await ReceiptPrintingService.printReceipt(
        payment: payment,
        taxpayer: _selectedTaxpayer!,
        collector: currentUser,
      );
      
      _showSuccess('Receipt printed successfully');
    } catch (e) {
      _showError('Error printing receipt: $e');
    }
  }
  
  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.errorColor,
        ),
      );
    }
  }
  
  void _showSuccess(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.successColor,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Record Payment'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Taxpayer Selection
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Taxpayer Information',
                              style: TextStyle(
                                fontSize: 16.0,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 12.0),
                            
                            // Taxpayer Dropdown
                            DropdownButtonFormField<Taxpayer>(
                              value: _selectedTaxpayer,
                              decoration: const InputDecoration(
                                labelText: 'Select Taxpayer',
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(Icons.person_outline, 
                                    color: AppColors.primaryColor),
                              ),
                              items: _taxpayers.map((taxpayer) {
                                return DropdownMenuItem(
                                  value: taxpayer,
                                  child: Text(
                                    '${taxpayer.ownerName} (${taxpayer.propertyNumber})',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                              onChanged: (value) {
                                setState(() {
                                  _selectedTaxpayer = value;
                                });
                              },
                              validator: (value) {
                                if (value == null) {
                                  return 'Please select a taxpayer';
                                }
                                return null;
                              },
                            ),
                            
                            if (_selectedTaxpayer != null) ...[
                              const SizedBox(height: 16.0),
                              _buildTaxpayerInfo(),
                            ],
                          ],
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 16.0),
                    
                    // Payment Details
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Payment Details',
                              style: TextStyle(
                                fontSize: 16.0,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 12.0),
                            
                            // Payment Type
                            const Text(
                              'Payment Type',
                              style: TextStyle(
                                fontWeight: FontWeight.w500,
                                fontSize: 14.0,
                              ),
                            ),
                            const SizedBox(height: 8.0),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildPaymentTypeChip(
                                    'Paid',
                                    PaymentType.cash,
                                    Icons.payment,
                                  ),
                                ),
                                const SizedBox(width: 8.0),
                                Expanded(
                                  child: _buildPaymentTypeChip(
                                    'Promise',
                                    PaymentType.promise,
                                    Icons.schedule,
                                  ),
                                ),
                                const SizedBox(width: 8.0),
                                Expanded(
                                  child: _buildPaymentTypeChip(
                                    'Refuse',
                                    PaymentType.refuse,
                                    Icons.do_not_disturb_on,
                                  ),
                                ),
                              ],
                            ),
                            
                            const SizedBox(height: 16.0),
                            
                            // Amount
                            CustomTextField(
                              controller: _amountController,
                              label: 'Amount',
                              hint: '0.00',
                              keyboardType: TextInputType.number,
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter amount';
                                }
                                final amount = double.tryParse(value);
                                if (amount == null || amount <= 0) {
                                  return 'Please enter a valid amount';
                                }
                                return null;
                              },
                              prefixIcon: const Icon(Icons.attach_money_outlined, 
                                  color: AppColors.primaryColor),
                            ),
                            
                            // Payment Date
                            const SizedBox(height: 16.0),
                            InkWell(
                              onTap: () => _selectDate(context),
                              child: InputDecorator(
                                decoration: const InputDecoration(
                                  labelText: 'Payment Date',
                                  border: OutlineInputBorder(),
                                  prefixIcon: Icon(Icons.calendar_today, 
                                      color: AppColors.primaryColor),
                                ),
                                child: Text(
                                  '${_paymentDate.day}/${_paymentDate.month}/${_paymentDate.year}',
                                ),
                              ),
                            ),
                            
                            // Promise Date (conditional)
                            if (_selectedPaymentType == PaymentType.promise) ...[
                              const SizedBox(height: 16.0),
                              InkWell(
                                onTap: () => _selectDate(context, isPromiseDate: true),
                                child: InputDecorator(
                                  decoration: const InputDecoration(
                                    labelText: 'Promise Date',
                                    border: OutlineInputBorder(),
                                    prefixIcon: Icon(Icons.event_available, 
                                        color: AppColors.primaryColor),
                                  ),
                                  child: Text(
                                    _promiseDate != null
                                        ? '${_promiseDate!.day}/${_promiseDate!.month}/${_promiseDate!.year}'
                                        : 'Select promise date',
                                  ),
                                ),
                              ),
                            ],
                            
                            // Refuse Reason (conditional)
                            if (_selectedPaymentType == PaymentType.refuse) ...[
                              const SizedBox(height: 16.0),
                              DropdownButtonFormField<String>(
                                value: _refuseReason,
                                decoration: const InputDecoration(
                                  labelText: 'Reason for Refusal',
                                  border: OutlineInputBorder(),
                                  prefixIcon: Icon(Icons.info_outline, 
                                      color: AppColors.primaryColor),
                                ),
                                items: _refuseReasons.map((reason) {
                                  return DropdownMenuItem(
                                    value: reason,
                                    child: Text(reason),
                                  );
                                }).toList(),
                                onChanged: (value) {
                                  setState(() {
                                    _refuseReason = value;
                                  });
                                },
                                validator: (value) {
                                  if (_selectedPaymentType == PaymentType.refuse && 
                                      (value == null || value.isEmpty)) {
                                    return 'Please select a reason';
                                  }
                                  return null;
                                },
                              ),
                            ],
                            
                            // Receipt Number
                            const SizedBox(height: 16.0),
                            CustomTextField(
                              controller: _receiptNumberController,
                              label: 'Receipt Number',
                              enabled: false, // Auto-generated, not editable
                              prefixIcon: const Icon(Icons.receipt_outlined, 
                                  color: AppColors.primaryColor),
                            ),
                            
                            // Notes
                            const SizedBox(height: 16.0),
                            CustomTextField(
                              controller: _notesController,
                              label: 'Notes (Optional)',
                              maxLines: 3,
                              prefixIcon: const Icon(Icons.note_outlined, 
                                  color: AppColors.primaryColor),
                            ),
                          ],
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 24.0),
                    
                    // Save Button
                    ElevatedButton(
                      onPressed: _isLoading ? null : _processPayment,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16.0),
                        backgroundColor: AppColors.primaryColor,
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text('Record Payment'),
                    ),
                    
                    const SizedBox(height: 16.0),
                    
                    // Print Receipt Button (for existing payments)
                    if (_isEditMode) ...[
                      OutlinedButton.icon(
                        onPressed: _isLoading ? null : () {
                          // TODO: Implement reprint receipt
                        },
                        icon: const Icon(Icons.print_outlined),
                        label: const Text('Print Receipt'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16.0),
                          side: const BorderSide(color: AppColors.primaryColor),
                        ),
                      ),
                      const SizedBox(height: 16.0),
                    ],
                    
                    // Cancel Button
                    OutlinedButton(
                      onPressed: _isLoading
                          ? null
                          : () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16.0),
                        side: const BorderSide(color: Colors.grey),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildTaxpayerInfo() {
    if (_selectedTaxpayer == null) return const SizedBox.shrink();
    
    return Container(
      padding: const EdgeInsets.all(12.0),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(8.0),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.person_outline, size: 18.0, color: Colors.grey),
              const SizedBox(width: 8.0),
              Text(
                _selectedTaxpayer!.ownerName,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 4.0),
          Row(
            children: [
              const Icon(Icons.home_outlined, size: 18.0, color: Colors.grey),
              const SizedBox(width: 8.0),
              Expanded(
                child: Text(
                  _selectedTaxpayer!.propertyNumber,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4.0),
          Row(
            children: [
              const Icon(Icons.phone_android_outlined, size: 18.0, color: Colors.grey),
              const SizedBox(width: 8.0),
              Text(_selectedTaxpayer!.mobileNumber),
            ],
          ),
          const SizedBox(height: 8.0),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
            decoration: BoxDecoration(
              color: _selectedTaxpayer!.outstandingTaxAmount > 0 
                  ? Colors.orange[50] 
                  : Colors.green[50],
              borderRadius: BorderRadius.circular(12.0),
              border: Border.all(
                color: _selectedTaxpayer!.outstandingTaxAmount > 0 
                    ? Colors.orange[100]! 
                    : Colors.green[100]!,
              ),
            ),
            child: Text(
              'Outstanding: \$${_selectedTaxpayer!.outstandingTaxAmount.toStringAsFixed(2)}',
              style: TextStyle(
                color: _selectedTaxpayer!.outstandingTaxAmount > 0 
                    ? Colors.orange[800] 
                    : Colors.green[800],
                fontSize: 12.0,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentTypeChip(String label, PaymentType type, IconData icon) {
    final isSelected = _selectedPaymentType == type;
    
    return ChoiceChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 16.0,
            color: isSelected ? Colors.white : AppColors.primaryColor,
          ),
          const SizedBox(width: 4.0),
          Text(label),
        ],
      ),
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          _selectedPaymentType = type;
          if (type == PaymentType.refuse) {
            _amountController.text = '0.00';
          }
        });
      },
      backgroundColor: Colors.white,
      selectedColor: AppColors.primaryColor,
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : Colors.black87,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20.0),
        side: BorderSide(
          color: isSelected ? AppColors.primaryColor : Colors.grey[300]!,
        ),
      ),
    );
  }
  
  bool get _isEditMode => widget.taxpayer != null;
}
