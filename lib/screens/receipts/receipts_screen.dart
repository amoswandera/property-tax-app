import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:printing/printing.dart';
import 'package:property_tax_app/constants/app_constants.dart';
import 'package:property_tax_app/models/payment.dart';
import 'package:property_tax_app/models/taxpayer.dart';
import 'package:property_tax_app/models/user.dart' as app_user;
import 'package:property_tax_app/providers/auth_provider.dart';
import 'package:property_tax_app/screens/receipts/widgets/receipt_filter_sheet.dart';
import 'package:property_tax_app/screens/receipts/widgets/receipt_list_item.dart';
import 'package:property_tax_app/services/payment_service.dart';
import 'package:property_tax_app/services/receipt_service.dart';
import 'package:intl/intl.dart';

class ReceiptsScreen extends StatefulWidget {
  const ReceiptsScreen({Key? key}) : super(key: key);

  @override
  State<ReceiptsScreen> createState() => _ReceiptsScreenState();
}

class _ReceiptsScreenState extends State<ReceiptsScreen> {
  final TextEditingController _searchController = TextEditingController();
  final PaymentService _paymentService = PaymentService();
  final ReceiptPrintingService _receiptService = ReceiptPrintingService();
  
  // Placeholder methods for missing services
  Future<Taxpayer?> _getTaxpayer(String taxpayerId) async {
    // TODO: Implement taxpayer fetching
    return null;
  }
  
  Future<app_user.User?> _getUser(String userId) async {
    // TODO: Implement user fetching
    return null;
  }
  
  // For bulk operations
  final Set<String> _selectedReceipts = {};
  bool _isBulkMode = false;
  
  List<Payment> _receipts = [];
  List<Payment> _filteredReceipts = [];
  bool _isLoading = true;
  String _searchQuery = '';
  DateTimeRange? _dateRange;
  String? _selectedStatus;
  String? _selectedPaymentType;

  @override
  void initState() {
    super.initState();
    _loadReceipts();
  }

  Future<void> _loadReceipts() async {
    setState(() => _isLoading = true);
    try {
      final user = context.read<AuthProvider>().user;
      final receipts = await _paymentService.getPayments(collectorId: user?.id);
      setState(() {
        _receipts = receipts;
        _filteredReceipts = receipts;
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load receipts: $e')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _applyFilters() {
    setState(() {
      _filteredReceipts = _receipts.where((receipt) {
        // Search query filter
        final matchesSearch = _searchQuery.isEmpty ||
            receipt.transactionId.toLowerCase().contains(_searchQuery.toLowerCase()) ||
            receipt.taxpayerId.toLowerCase().contains(_searchQuery.toLowerCase());

        // Date range filter
        final matchesDateRange = _dateRange == null ||
            (receipt.paymentDate.isAfter(_dateRange!.start) &&
                receipt.paymentDate.isBefore(_dateRange!.end.add(const Duration(days: 1))));

        // Status filter
        final matchesStatus = _selectedStatus == null ||
            receipt.status.toString().split('.').last == _selectedStatus;

        // Payment type filter
        final matchesPaymentType = _selectedPaymentType == null ||
            receipt.paymentType.toString().split('.').last == _selectedPaymentType;

        return matchesSearch && matchesDateRange && matchesStatus && matchesPaymentType;
      }).toList();
    });
  }

  void _showFilterSheet() async {
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => ReceiptFilterSheet(
        initialDateRange: _dateRange,
        initialStatus: _selectedStatus,
        initialPaymentType: _selectedPaymentType,
      ),
    );

    if (result != null) {
      setState(() {
        _dateRange = result['dateRange'] as DateTimeRange?;
        _selectedStatus = result['status'] as String?;
        _selectedPaymentType = result['paymentType'] as String?;
        _applyFilters();
      });
    }
  }

  void _onSearch(String query) {
    setState(() {
      _searchQuery = query;
      _applyFilters();
    });
  }

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _searchQuery = '';
      _dateRange = null;
      _selectedStatus = null;
      _selectedPaymentType = null;
      _filteredReceipts = List.from(_receipts);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _isBulkMode
            ? Text('${_selectedReceipts.length} selected')
            : const Text('Receipt Management'),
        leading: _isBulkMode
            ? IconButton(
                icon: const Icon(Icons.close),
                onPressed: _toggleBulkMode,
                tooltip: 'Cancel',
              )
            : null,
        actions: [
          if (!_isBulkMode) ...[
            IconButton(
              icon: const Icon(Icons.filter_list),
              onPressed: _showFilterSheet,
              tooltip: 'Filter receipts',
            ),
            if (_dateRange != null || _selectedStatus != null || _selectedPaymentType != null)
              TextButton(
                onPressed: _clearFilters,
                child: const Text(
                  'Clear',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            IconButton(
              icon: const Icon(Icons.select_all),
              onPressed: _toggleBulkMode,
              tooltip: 'Select multiple',
            ),
          ] else ...[
            if (_selectedReceipts.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.check_box_outline_blank),
                onPressed: () {
                  setState(() {
                    _selectedReceipts.clear();
                  });
                },
                tooltip: 'Deselect all',
              ),
            if (_selectedReceipts.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.check_box),
                onPressed: () {
                  setState(() {
                    _selectedReceipts.addAll(
                        _filteredReceipts.map((r) => r.id).toSet());
                  });
                },
                tooltip: 'Select all',
              ),
          ],
        ],
      ),
      body: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search receipts...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => _onSearch(''),
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8.0),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor: Colors.grey[200],
                contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16.0),
              ),
              onChanged: _onSearch,
            ),
          ),
          
          // Active filters
          if (_dateRange != null || _selectedStatus != null || _selectedPaymentType != null)
            _buildActiveFilters(),
          
          // Receipts list
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredReceipts.isEmpty
                    ? _buildEmptyState()
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 16.0),
                        itemCount: _filteredReceipts.length,
                        itemBuilder: (context, index) {
                          final receipt = _filteredReceipts[index];
                          return _isBulkMode
                          ? CheckboxListTile(
                              title: ReceiptListItem(
                                receipt: receipt,
                                onTap: () {
                                  _toggleReceiptSelection(
                                      receipt.id, !_selectedReceipts.contains(receipt.id));
                                },
                                onPrint: null,
                                onShare: null,
                                showActions: false,
                              ),
                              value: _selectedReceipts.contains(receipt.id),
                              onChanged: (selected) {
                                _toggleReceiptSelection(receipt.id, selected);
                              },
                              controlAffinity: ListTileControlAffinity.leading,
                            )
                          : ReceiptListItem(
                              receipt: receipt,
                              onTap: () {
                                // Navigate to receipt details
                                // Navigator.push(...);
                              },
                              onPrint: () => _printReceipt(receipt),
                              onShare: () => _shareReceipt(receipt),
                            );
                        },
                      ),
          ),
        ],
      ),
      floatingActionButton: _isBulkMode && _selectedReceipts.isNotEmpty
          ? FloatingActionButton.extended(
              onPressed: () => _showBulkActions(context),
              icon: const Icon(Icons.done_all),
              label: Text('${_selectedReceipts.length} Selected'),
            )
          : null,
    );
  }

  Widget _buildActiveFilters() {
    final filters = <Widget>[];
    
    if (_dateRange != null) {
      final dateFormat = DateFormat('MMM d, y');
      filters.add(
        Chip(
          label: Text(
            '${dateFormat.format(_dateRange!.start)} - ${dateFormat.format(_dateRange!.end)}',
          ),
          deleteIcon: const Icon(Icons.close, size: 16),
          onDeleted: () {
            setState(() {
              _dateRange = null;
              _applyFilters();
            });
          },
        ),
      );
    }
    
    if (_selectedStatus != null) {
      filters.add(
        Chip(
          label: Text(_selectedStatus!),
          deleteIcon: const Icon(Icons.close, size: 16),
          onDeleted: () {
            setState(() {
              _selectedStatus = null;
              _applyFilters();
            });
          },
        ),
      );
    }
    
    if (_selectedPaymentType != null) {
      filters.add(
        Chip(
          label: Text(_selectedPaymentType!),
          deleteIcon: const Icon(Icons.close, size: 16),
          onDeleted: () {
            setState(() {
              _selectedPaymentType = null;
              _applyFilters();
            });
          },
        ),
      );
    }
    
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: Wrap(
        spacing: 8.0,
        runSpacing: 8.0,
        children: filters,
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.receipt_long,
            size: 64,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16),
          Text(
            'No receipts found',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'Try adjusting your search or filter criteria',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.grey[600],
                ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _clearFilters,
            child: const Text('Clear all filters'),
          ),
        ],
      ),
    );
  }

  Future<void> _printReceipt(Payment receipt) async {
    try {
      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      // Fetch additional data needed for the receipt
      final taxpayer = await _getTaxpayer(receipt.taxpayerId);
      final collector = await _getUser(receipt.collectorId);

      if (taxpayer == null || collector == null) {
        throw Exception('Could not load taxpayer or collector data');
      }

      // Generate the PDF
      final pdfBytes = await _receiptService.generateReceiptPdf(
        payment: receipt,
        taxpayer: taxpayer,
        collector: collector,
      );

      // Close loading dialog
      if (context.mounted) {
        Navigator.of(context).pop();
      }

      // Show print dialog
      await Printing.layoutPdf(
        onLayout: (format) => pdfBytes,
        name: 'Receipt_${receipt.receiptNumber}',
      );
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context).pop(); // Close loading dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to print receipt: $e')),
        );
      }
    }
  }

  Future<void> _shareReceipt(Payment receipt) async {
    try {
      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      // Fetch additional data needed for the receipt
      final taxpayer = await _getTaxpayer(receipt.taxpayerId);
      final collector = await _getUser(receipt.collectorId);

      if (taxpayer == null || collector == null) {
        throw Exception('Could not load taxpayer or collector data');
      }

      // Generate the PDF
      final pdfBytes = await _receiptService.generateReceiptPdf(
        payment: receipt,
        taxpayer: taxpayer,
        collector: collector,
      );

      // Save to temporary file
      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/receipt_${receipt.receiptNumber}.pdf');
      await file.writeAsBytes(pdfBytes);

      // Close loading dialog
      if (context.mounted) {
        Navigator.of(context).pop();
      }

      // Share the file
      await Share.shareFiles(
        [file.path],
        text: 'Receipt #${receipt.receiptNumber}',
        subject: 'Receipt for payment #${receipt.id}',
      );
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context).pop(); // Close loading dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to share receipt: $e')),
        );
      }
    }
  }

  Future<void> _exportReceiptsToPdf(List<Payment> receipts) async {
    try {
      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const AlertDialog(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Generating PDF...'),
            ],
          ),
        ),
      );

      // Generate a single PDF with all receipts
      final pdf = await _receiptService.generateBulkReceiptsPdf(
        payments: receipts,
        getTaxpayer: _getTaxpayer,
        getUser: _getUser,
      );

      // Close loading dialog
      if (context.mounted) {
        Navigator.of(context).pop();
      }

      // Save to downloads folder
      final directory = await getApplicationDocumentsDirectory();
      final file = File('${directory.path}/receipts_${DateTime.now().millisecondsSinceEpoch}.pdf');
      await file.writeAsBytes(pdf);

      // Show success message with option to open the file
      if (context.mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Export Complete'),
            content: Text('Receipts exported to: ${file.path}'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  // Open the file with the default PDF viewer
                  // You might need to use a package like 'open_file' for this
                },
                child: const Text('Open File'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context).pop(); // Close loading dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to export receipts: $e')),
        );
      }
    }
  }

  Future<void> _emailReceipts(List<Payment> receipts) async {
    try {
      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      // Generate a single PDF with all receipts
      final pdfBytes = await _receiptService.generateBulkReceiptsPdf(
        payments: receipts,
        getTaxpayer: _getTaxpayer,
        getUser: _getUser,
      );

      // Save to temporary file
      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/receipts_${DateTime.now().millisecondsSinceEpoch}.pdf');
      await file.writeAsBytes(pdfBytes);

      // Close loading dialog
      if (context.mounted) {
        Navigator.of(context).pop();
      }

      // Create email intent
      final emailLaunchUri = Uri(
        scheme: 'mailto',
        queryParameters: {
          'subject': 'Receipts for ${DateTime.now().toString().split(' ')[0]}',
          'body': 'Please find attached the requested receipts.',
        },
      );

      // Share the file via email (user will need to select email app)
      await Share.shareFiles(
        [file.path],
        text: 'Receipts',
        subject: 'Receipts for ${DateTime.now().toString().split(' ')[0]}',
      );
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context).pop(); // Close loading dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to email receipts: $e')),
        );
      }
    }
  }

  void _showBulkActions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.download),
              title: const Text('Export Selected to PDF'),
              onTap: () {
                Navigator.pop(context);
                final selectedReceipts = _receipts
                    .where((r) => _selectedReceipts.contains(r.id))
                    .toList();
                _exportReceiptsToPdf(selectedReceipts);
              },
            ),
            ListTile(
              leading: const Icon(Icons.email),
              title: const Text('Email Selected Receipts'),
              onTap: () {
                Navigator.pop(context);
                final selectedReceipts = _receipts
                    .where((r) => _selectedReceipts.contains(r.id))
                    .toList();
                _emailReceipts(selectedReceipts);
              },
            ),
            ListTile(
              leading: const Icon(Icons.print),
              title: const Text('Print Selected Receipts'),
              onTap: () {
                Navigator.pop(context);
                final selectedReceipts = _receipts
                    .where((r) => _selectedReceipts.contains(r.id))
                    .toList();
                _printMultipleReceipts(selectedReceipts);
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.close),
              title: const Text('Cancel'),
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _printMultipleReceipts(List<Payment> receipts) async {
    try {
      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const AlertDialog(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Preparing receipts for printing...'),
            ],
          ),
        ),
      );

      // Generate a single PDF with all receipts
      final pdfBytes = await _receiptService.generateBulkReceiptsPdf(
        payments: receipts,
        getTaxpayer: _getTaxpayer,
        getUser: _getUser,
      );

      // Close loading dialog
      if (context.mounted) {
        Navigator.of(context).pop();
      }

      // Show print dialog
      await Printing.layoutPdf(
        onLayout: (format) => pdfBytes,
        name: 'Receipts_Batch_${DateTime.now().millisecondsSinceEpoch}',
      );
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context).pop(); // Close loading dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to print receipts: $e')),
        );
      }
    }
  }

  void _toggleBulkMode() {
    setState(() {
      _isBulkMode = !_isBulkMode;
      if (!_isBulkMode) {
        _selectedReceipts.clear();
      }
    });
  }

  void _toggleReceiptSelection(String receiptId, bool? selected) {
    setState(() {
      if (selected == true) {
        _selectedReceipts.add(receiptId);
      } else {
        _selectedReceipts.remove(receiptId);
      }
    });
  }
}
