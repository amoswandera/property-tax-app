import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:provider/provider.dart';

import 'package:property_tax_app/constants/app_colors.dart';
import 'package:property_tax_app/constants/app_constants.dart';
import 'package:property_tax_app/models/payment.dart';
import 'package:property_tax_app/providers/auth_provider.dart';
import 'package:property_tax_app/screens/payments/payment_details_screen.dart';
import 'package:property_tax_app/services/receipt_service.dart';
import 'package:property_tax_app/widgets/loading_indicator.dart';

class PaymentHistoryScreen extends StatefulWidget {
  static const String routeName = '/payments/history';
  
  final String? taxpayerId;
  
  const PaymentHistoryScreen({
    Key? key,
    this.taxpayerId,
  }) : super(key: key);

  @override
  State<PaymentHistoryScreen> createState() => _PaymentHistoryScreenState();
}

class _PaymentHistoryScreenState extends State<PaymentHistoryScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final TextEditingController _searchController = TextEditingController();
  
  List<Payment> _payments = [];
  List<Payment> _filteredPayments = [];
  bool _isLoading = true;
  bool _hasMore = true;
  int _limit = 20;
  DocumentSnapshot? _lastDocument;
  
  // Filters
  DateTimeRange? _dateRange;
  PaymentStatus? _selectedStatus;
  PaymentType? _selectedPaymentType;
  String? _selectedCollectorId;
  String? _selectedDistrictId;
  
  // Filter options
  final Map<PaymentStatus, String> _statusOptions = {
    PaymentStatus.completed: 'Completed',
    PaymentStatus.pending: 'Pending',
    PaymentStatus.failed: 'Failed',
  };
  
  final Map<PaymentType, String> _paymentTypeOptions = {
    PaymentType.cash: 'Cash',
    PaymentType.bankTransfer: 'Bank Transfer',
    PaymentType.mobileMoney: 'Mobile Money',
    PaymentType.cheque: 'Cheque',
    PaymentType.promise: 'Promise to Pay',
    PaymentType.refuse: 'Refused',
  };
  
  // Collectors and districts for filtering
  List<Map<String, dynamic>> _collectors = [];
  List<Map<String, dynamic>> _districts = [];

  @override
  void initState() {
    super.initState();
    
    // Set default date range to last 30 days
    final now = DateTime.now();
    _dateRange = DateTimeRange(
      start: now.subtract(const Duration(days: 30)),
      end: now,
    );
    
    _loadInitialData();
    _searchController.addListener(_filterPayments);
  }
  
  Future<void> _loadInitialData() async {
    await Future.wait([
      _loadPayments(),
      _loadCollectors(),
      _loadDistricts(),
    ]);
    
    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }
  
  Future<void> _loadCollectors() async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .where('role', isEqualTo: 'collector')
          .get();
          
      _collectors = snapshot.docs
          .map((doc) => {
                'id': doc.id,
                'name': '${doc['firstName']} ${doc['lastName']}'.trim(),
              })
          .toList();
    } catch (e) {
      debugPrint('Error loading collectors: $e');
    }
  }
  
  Future<void> _loadDistricts() async {
    try {
      final snapshot = await _firestore.collection('districts').get();
      _districts = snapshot.docs
          .map((doc) => {
                'id': doc.id,
                'name': doc['name'],
              })
          .toList();
    } catch (e) {
      debugPrint('Error loading districts: $e');
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadPayments({bool loadMore = false}) async {
    if (!loadMore) {
      setState(() {
        _isLoading = true;
        _hasMore = true;
        _lastDocument = null;
      });
    }
    
    try {
      Query query = _firestore
          .collection('payments')
          .orderBy('paymentDate', descending: true)
          .limit(_limit);
          
      // Apply date range filter
      if (_dateRange != null) {
        query = query
            .where('paymentDate', isGreaterThanOrEqualTo: _dateRange!.start)
            .where('paymentDate', isLessThanOrEqualTo: _dateRange!.end);
      }
      
      // Apply status filter
      if (_selectedStatus != null) {
        query = query.where('status', isEqualTo: _selectedStatus.toString().split('.').last);
      }
      
      // Apply payment type filter
      if (_selectedPaymentType != null) {
        query = query.where('paymentType', isEqualTo: _selectedPaymentType.toString().split('.').last);
      }
      
      // Apply collector filter
      if (_selectedCollectorId != null) {
        query = query.where('collectedBy', isEqualTo: _selectedCollectorId);
      }
      
      // Apply district filter if user is admin
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      if (authProvider.user?.role == 'collector' && authProvider.user?.districtId != null) {
        query = query.where('districtId', isEqualTo: authProvider.user!.districtId);
      } else if (_selectedDistrictId != null) {
        query = query.where('districtId', isEqualTo: _selectedDistrictId);
      }
      
      // Apply pagination
      if (loadMore && _lastDocument != null) {
        query = query.startAfterDocument(_lastDocument!);
      }
      
      final snapshot = await query.get();
      
      if (mounted) {
        setState(() {
          if (loadMore) {
            _payments.addAll(snapshot.docs.map((doc) => Payment.fromMap(doc.data() as Map<String, dynamic>)));
          } else {
            _payments = snapshot.docs.map((doc) => Payment.fromMap(doc.data() as Map<String, dynamic>)).toList();
          }
          
          _hasMore = snapshot.docs.length == _limit;
          if (snapshot.docs.isNotEmpty) {
            _lastDocument = snapshot.docs.last;
          }
          
          _filterPayments();
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading payments: $e');
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading payments: $e')),
        );
      }
    }
  }

  void _filterPayments() {
    final searchTerm = _searchController.text.toLowerCase();
    
    setState(() {
      _filteredPayments = _payments.where((payment) {
        // Filter by search term
        final matchesSearch = searchTerm.isEmpty ||
            (payment.taxpayerName?.toLowerCase().contains(searchTerm) ?? false) ||
            payment.receiptNumber.toLowerCase().contains(searchTerm) ||
            (payment.notes?.toLowerCase().contains(searchTerm) ?? false);
            
        // Filter by status
        final matchesStatus = _selectedStatus == null || 
            payment.status == _selectedStatus;
            
        // Filter by payment type
        final matchesPaymentType = _selectedPaymentType == null ||
            payment.paymentType == _selectedPaymentType;
            
        // Filter by collector
        final matchesCollector = _selectedCollectorId == null ||
            payment.collectedBy == _selectedCollectorId;
            
        return matchesSearch && matchesStatus && matchesPaymentType && matchesCollector;
      }).toList();
    });
  }

  Future<void> _selectDateRange(BuildContext context, StateSetter setState) async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDateRange: _dateRange,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Theme.of(context).primaryColor,
              onPrimary: Colors.white,
              surface: Theme.of(context).scaffoldBackgroundColor,
              onSurface: Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black,
            ),
            dialogBackgroundColor: Theme.of(context).scaffoldBackgroundColor,
          ),
          child: child!,
        );
      },
    );
    
    if (picked != null) {
      setState(() {
        _dateRange = picked;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Payment History'),
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                builder: (context) => _buildFilterSheet(),
              ).then((value) {
                if (value != null) {
                  setState(() {
                    _selectedStatus = value['status'];
                    _selectedPaymentType = value['paymentType'];
                    _selectedCollectorId = value['collectorId'];
                    _selectedDistrictId = value['districtId'];
                    _dateRange = value['dateRange'];
                  });
                  
                  // Reload data with new filters
                  _loadPayments();
                }
              });
            },
            tooltip: 'Filters',
          ),
        ],
      ),
      body: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 8.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search by name, receipt, or notes...',
                prefixIcon: const Icon(Icons.search, color: Colors.grey),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close, size: 20.0, color: Colors.grey),
                        onPressed: () {
                          _searchController.clear();
                          _filterPayments();
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8.0),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor: Theme.of(context).brightness == Brightness.light
                    ? Colors.grey[100]
                    : Colors.grey[800],
                contentPadding: const EdgeInsets.symmetric(vertical: 0.0, horizontal: 16.0),
              ),
              onSubmitted: (_) => _filterPayments(),
            ),
          ),
          
          // Summary cards
          _buildSummaryCards(),
          
          // Active filters
          _buildActiveFilters(),
          
          // Payment list
          Expanded(
            child: _isLoading && _payments.isEmpty
                ? const Center(child: LoadingIndicator())
                : _filteredPayments.isEmpty
                    ? _buildEmptyState()
                    : NotificationListener<ScrollNotification>(
                        onNotification: (ScrollNotification scrollInfo) {
                          if (!_isLoading &&
                              _hasMore &&
                              scrollInfo.metrics.pixels ==
                                  scrollInfo.metrics.maxScrollExtent) {
                            _loadPayments(loadMore: true);
                            return true;
                          }
                          return false;
                        },
                        child: RefreshIndicator(
                          onRefresh: _loadPayments,
                          child: ListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                            itemCount: _filteredPayments.length + (_hasMore ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index == _filteredPayments.length) {
                                return const Padding(
                                  padding: EdgeInsets.all(16.0),
                                  child: Center(
                                    child: SizedBox(
                                      width: 24.0,
                                      height: 24.0,
                                      child: CircularProgressIndicator(strokeWidth: 2.0),
                                    ),
                                  ),
                                );
                              }
                              return _buildPaymentItem(_filteredPayments[index]);
                            },
                          ),
                        ),
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.pushNamed(context, '/payments/record');
        },
        icon: const Icon(Icons.add),
        label: const Text('New Payment'),
      ),
    );
  }

  Widget _buildPaymentItem(Payment payment) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8.0),
      elevation: 1.0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8.0),
        side: BorderSide(
          color: Colors.grey.shade200,
          width: 1.0,
        ),
      ),
      child: InkWell(
        onTap: () {
          Navigator.pushNamed(
            context,
            PaymentDetailsScreen.routeName,
            arguments: payment,
          );
        },
        borderRadius: BorderRadius.circular(8.0),
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Row(
            children: [
              // Status indicator
              Container(
                width: 4.0,
                height: 60.0,
                decoration: BoxDecoration(
                  color: _getStatusColor(payment.status),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(4.0),
                    bottomLeft: Radius.circular(4.0),
                  ),
                ),
              ),
              const SizedBox(width: 12.0),
              
              // Payment icon
              Container(
                padding: const EdgeInsets.all(8.0),
                decoration: BoxDecoration(
                  color: _getStatusColor(payment.status).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _getPaymentTypeIcon(payment.paymentType),
                  color: _getStatusColor(payment.status),
                  size: 20.0,
                ),
              ),
              const SizedBox(width: 12.0),
              
              // Payment details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      payment.taxpayerName ?? 'Unknown Taxpayer',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15.0,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2.0),
                    Text(
                      '${_getPaymentTypeText(payment.paymentType)} • ${payment.receiptNumber}',
                      style: TextStyle(
                        fontSize: 12.0,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 4.0),
                    Text(
                      DateFormat('MMM d, y • h:mm a').format(payment.paymentDate),
                      style: TextStyle(
                        fontSize: 11.0, 
                        color: Colors.grey.shade500,
                      ),
                    ),
                    if (payment.status == PaymentStatus.pending && payment.promiseDate != null) ...[
                      const SizedBox(height: 2.0),
                      Row(
                        children: [
                          Icon(Icons.schedule, size: 12.0, color: Colors.orange.shade700),
                          const SizedBox(width: 4.0),
                          Text(
                            'Promise: ${DateFormat('MMM d, y').format(payment.promiseDate!)}',
                            style: TextStyle(
                              fontSize: 11.0,
                              color: Colors.orange.shade700,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              
              // Amount and status
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '\$${payment.amount.toStringAsFixed(2)}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: _getStatusColor(payment.status),
                      fontSize: 15.0,
                    ),
                  ),
                  const SizedBox(height: 4.0),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 2.0),
                    decoration: BoxDecoration(
                      color: _getStatusColor(payment.status).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12.0),
                    ),
                    child: Text(
                      _getStatusText(payment.status),
                      style: TextStyle(
                        color: _getStatusColor(payment.status),
                        fontSize: 10.0,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20.0),
                decoration: BoxDecoration(
                  color: Theme.of(context).primaryColor.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.receipt_long_rounded,
                  size: 56.0,
                  color: Theme.of(context).primaryColor,
                ),
              ),
              const SizedBox(height: 24.0),
              Text(
                _searchController.text.isNotEmpty
                    ? 'No matching payments found'
                    : 'No payments recorded yet',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18.0,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).textTheme.titleLarge?.color,
                ),
              ),
              const SizedBox(height: 8.0),
              Text(
                _searchController.text.isNotEmpty
                    ? 'Try adjusting your search or filters'
                    : 'Start by recording your first payment',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.0,
                  color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.7),
                ),
              ),
              const SizedBox(height: 24.0),
              if (_searchController.text.isNotEmpty || 
                  _selectedStatus != null || 
                  _selectedPaymentType != null ||
                  _selectedCollectorId != null ||
                  _selectedDistrictId != null ||
                  _dateRange != null)
                OutlinedButton.icon(
                  onPressed: () {
                    setState(() {
                      _searchController.clear();
                      _selectedStatus = null;
                      _selectedPaymentType = null;
                      _selectedCollectorId = null;
                      _selectedDistrictId = null;
                      _dateRange = null;
                    });
                    _loadPayments();
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('Clear all filters'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8.0),
                    ),
                  ),
                )
              else
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pushNamed(context, '/payments/record');
                  },
                  icon: const Icon(Icons.add_rounded, size: 20.0),
                  label: const Text('Record Payment'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8.0),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // Get the display text for a payment status
  String _getStatusText(PaymentStatus status) {
    switch (status) {
      case PaymentStatus.completed:
        return 'Completed';
      case PaymentStatus.pending:
        return 'Pending';
      case PaymentStatus.failed:
        return 'Failed';
      default:
        return 'Unknown';
    }
  }

  // Get the display text for a payment type
  String _getPaymentTypeText(PaymentType type) {
    return _paymentTypeOptions[type] ?? 'Unknown';
  }

  // Get the icon for a payment type
  IconData _getPaymentTypeIcon(PaymentType type) {
    switch (type) {
      case PaymentType.cash:
        return Icons.money;
      case PaymentType.bankTransfer:
        return Icons.account_balance;
      case PaymentType.mobileMoney:
        return Icons.phone_android;
      case PaymentType.cheque:
        return Icons.receipt;
      case PaymentType.promise:
        return Icons.schedule;
      case PaymentType.refuse:
        return Icons.block;
      default:
        return Icons.payment;
    }
  }

  // Build the filter bottom sheet
  Widget _buildFilterSheet() {
    return StatefulBuilder(
      builder: (context, StateSetter setState) {
        return Container(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Filter Payments',
                    style: TextStyle(
                      fontSize: 18.0,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(),
              const SizedBox(height: 8.0),
              
              // Date Range Picker
              ListTile(
                title: const Text('Date Range'),
                subtitle: Text(
                  _dateRange != null
                      ? '${DateFormat('MMM d, y').format(_dateRange!.start)} - ${DateFormat('MMM d, y').format(_dateRange!.end)}'
                      : 'Select date range',
                ),
                trailing: const Icon(Icons.calendar_today),
                onTap: () => _selectDateRange(context, setState),
              ),
              
              // Status Dropdown
              DropdownButtonFormField<PaymentStatus?>(
                decoration: const InputDecoration(
                  labelText: 'Status',
                  contentPadding: EdgeInsets.symmetric(horizontal: 12.0),
                ),
                value: _selectedStatus,
                items: [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('All Statuses'),
                  ),
                  ..._statusOptions.entries.map((entry) {
                    return DropdownMenuItem(
                      value: entry.key,
                      child: Text(entry.value),
                    );
                  }).toList(),
                ],
                onChanged: (value) {
                  setState(() {
                    _selectedStatus = value;
                  });
                },
              ),
              
              // Payment Type Dropdown
              DropdownButtonFormField<PaymentType?>(
                decoration: const InputDecoration(
                  labelText: 'Payment Type',
                  contentPadding: EdgeInsets.symmetric(horizontal: 12.0),
                ),
                value: _selectedPaymentType,
                items: [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('All Types'),
                  ),
                  ..._paymentTypeOptions.entries.map((entry) {
                    return DropdownMenuItem(
                      value: entry.key,
                      child: Text(entry.value),
                    );
                  }).toList(),
                ],
                onChanged: (value) {
                  setState(() {
                    _selectedPaymentType = value;
                  });
                },
              ),
              
              // Collector Dropdown (only for admins)
              if (Provider.of<AuthProvider>(context, listen: false).user?.role == 'admin')
                DropdownButtonFormField<String?>(
                  decoration: const InputDecoration(
                    labelText: 'Collector',
                    contentPadding: EdgeInsets.symmetric(horizontal: 12.0),
                  ),
                  value: _selectedCollectorId,
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('All Collectors'),
                    ),
                    ..._collectors.map((collector) {
                      return DropdownMenuItem(
                        value: collector['id'],
                        child: Text(collector['name']),
                      );
                    }).toList(),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _selectedCollectorId = value;
                    });
                  },
                ),
              
              // District Dropdown (only for admins)
              if (Provider.of<AuthProvider>(context, listen: false).user?.role == 'admin')
                DropdownButtonFormField<String?>(
                  decoration: const InputDecoration(
                    labelText: 'District',
                    contentPadding: EdgeInsets.symmetric(horizontal: 12.0),
                  ),
                  value: _selectedDistrictId,
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('All Districts'),
                    ),
                    ..._districts.map((district) {
                      return DropdownMenuItem(
                        value: district['id'],
                        child: Text(district['name']),
                      );
                    }).toList(),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _selectedDistrictId = value;
                    });
                  },
                ),
              
              const SizedBox(height: 16.0),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        setState(() {
                          _selectedStatus = null;
                          _selectedPaymentType = null;
                          _selectedCollectorId = null;
                          _selectedDistrictId = null;
                          _dateRange = DateTimeRange(
                            start: DateTime.now().subtract(const Duration(days: 30)),
                            end: DateTime.now(),
                          );
                        });
                      },
                      child: const Text('Reset'),
                    ),
                  ),
                  const SizedBox(width: 16.0),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(context, {
                          'status': _selectedStatus,
                          'paymentType': _selectedPaymentType,
                          'collectorId': _selectedCollectorId,
                          'districtId': _selectedDistrictId,
                          'dateRange': _dateRange,
                        });
                      },
                      child: const Text('Apply Filters'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16.0),
            ],
          ),
        );
      },
    );
  }

  // Build summary cards showing payment statistics
  Widget _buildSummaryCards() {
    if (_isLoading && _payments.isEmpty) {
      return const SizedBox.shrink();
    }

    final totalAmount = _filteredPayments
        .where((p) => p.status == PaymentStatus.completed)
        .fold(0.0, (sum, p) => sum + p.amount);
        
    final pendingPayments = _filteredPayments
        .where((p) => p.status == PaymentStatus.pending)
        .length;
        
    final completedPayments = _filteredPayments
        .where((p) => p.status == PaymentStatus.completed)
        .length;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: Row(
        children: [
          _buildSummaryCard(
            'Total Collected',
            '${NumberFormat.currency(symbol: '\$').format(totalAmount)}',
            Icons.attach_money,
            Colors.green,
          ),
          const SizedBox(width: 8.0),
          _buildSummaryCard(
            'Completed',
            '$completedPayments',
            Icons.check_circle,
            Colors.blue,
          ),
          const SizedBox(width: 8.0),
          _buildSummaryCard(
            'Pending',
            '$pendingPayments',
            Icons.pending_actions,
            Colors.orange,
          ),
        ],
      ),
    );
  }

  // Build a single summary card
  Widget _buildSummaryCard(String title, String value, IconData icon, Color color) {
    return Expanded(
      child: Card(
        elevation: 2.0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8.0),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 12.0,
                      color: Colors.grey[600],
                    ),
                  ),
                  Icon(icon, size: 16.0, color: color),
                ],
              ),
              const SizedBox(height: 8.0),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 16.0,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Build the active filters row
  Widget _buildActiveFilters() {
    final activeFilters = <Widget>[];
    
    if (_selectedStatus != null) {
      activeFilters.add(_buildFilterChip(
        'Status: ${_statusOptions[_selectedStatus]}',
        onDeleted: () {
          setState(() {
            _selectedStatus = null;
          });
          _loadPayments();
        },
      ));
    }
    
    if (_selectedPaymentType != null) {
      activeFilters.add(_buildFilterChip(
        'Type: ${_paymentTypeOptions[_selectedPaymentType]}',
        onDeleted: () {
          setState(() {
            _selectedPaymentType = null;
          });
          _loadPayments();
        },
      ));
    }
    
    if (_selectedCollectorId != null) {
      final collector = _collectors.firstWhere(
        (c) => c['id'] == _selectedCollectorId,
        orElse: () => {'name': 'Unknown'} as Map<String, dynamic>,
      );
      activeFilters.add(_buildFilterChip(
        'Collector: ${collector['name']}',
        onDeleted: () {
          setState(() {
            _selectedCollectorId = null;
          });
          _loadPayments();
        },
      ));
    }
    
    if (_selectedDistrictId != null) {
      final district = _districts.firstWhere(
        (d) => d['id'] == _selectedDistrictId,
        orElse: () => {'name': 'Unknown'} as Map<String, dynamic>,
      );
      activeFilters.add(_buildFilterChip(
        'District: ${district['name']}',
        onDeleted: () {
          setState(() {
            _selectedDistrictId = null;
          });
          _loadPayments();
        },
      ));
    }
    
    if (_dateRange != null) {
      activeFilters.add(_buildFilterChip(
        '${DateFormat('MMM d').format(_dateRange!.start)} - ${DateFormat('MMM d, y').format(_dateRange!.end)}',
        onDeleted: () {
          setState(() {
            final now = DateTime.now();
            _dateRange = DateTimeRange(
              start: now.subtract(const Duration(days: 30)),
              end: now,
            );
          });
          _loadPayments();
        },
      ));
    }
    
    if (activeFilters.isEmpty) {
      return const SizedBox.shrink();
    }
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
      height: 50.0,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          ...activeFilters,
          if (activeFilters.isNotEmpty)
            TextButton(
              onPressed: () {
                setState(() {
                  _selectedStatus = null;
                  _selectedPaymentType = null;
                  _selectedCollectorId = null;
                  _selectedDistrictId = null;
                  final now = DateTime.now();
                  _dateRange = DateTimeRange(
                    start: now.subtract(const Duration(days: 30)),
                    end: now,
                  );
                });
                _loadPayments();
              },
              child: const Text('Clear All'),
            ),
        ],
      ),
    );
  }
  
  // Helper to build a filter chip
  Widget _buildFilterChip(String label, {VoidCallback? onDeleted}) {
    return Container(
      margin: const EdgeInsets.only(right: 8.0),
      child: Chip(
        label: Text(label, style: const TextStyle(fontSize: 12.0)),
        backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
        deleteIcon: const Icon(Icons.close, size: 16.0),
        onDeleted: onDeleted,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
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
}
