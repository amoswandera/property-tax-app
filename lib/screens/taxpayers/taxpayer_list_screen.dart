import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';

import 'package:property_tax_app/constants/app_colors.dart';
import 'package:property_tax_app/constants/app_constants.dart';
import 'package:property_tax_app/models/taxpayer.dart';
import 'package:property_tax_app/models/user.dart' as app_user;
import 'package:property_tax_app/providers/auth_provider.dart';
import 'package:property_tax_app/screens/taxpayers/add_edit_taxpayer_screen.dart';
import 'package:property_tax_app/screens/taxpayers/taxpayer_details_screen.dart';

class TaxpayerListScreen extends StatefulWidget {
  static const String routeName = '/taxpayers';

  const TaxpayerListScreen({Key? key}) : super(key: key);

  @override
  State<TaxpayerListScreen> createState() => _TaxpayerListScreenState();
}

class _TaxpayerListScreenState extends State<TaxpayerListScreen> {
  bool _isLoading = true;
  final List<Taxpayer> _taxpayers = [];
  final TextEditingController _searchController = TextEditingController();
  List<Taxpayer> _filteredTaxpayers = [];
  String? _selectedDistrict;
  String? _selectedStatus;
  StreamSubscription<QuerySnapshot>? _taxpayerSubscription;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_filterTaxpayers);
    _setupTaxpayerListener();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _taxpayerSubscription?.cancel();
    super.dispose();
  }

  void _setupTaxpayerListener() {
    final authProvider = context.read<AuthProvider>();
    final currentUser = authProvider.user;
    
    if (currentUser == null) {
      setState(() => _isLoading = false);
      return;
    }

    try {
      // Get the appropriate query based on user role
      Query query = FirebaseFirestore.instance
          .collection('taxpayers')
          .orderBy('createdAt', descending: true);

      // If user is a collector, only show their district's taxpayers
      if (currentUser.role == 'collector' && currentUser.districtId != null) {
        query = query.where('districtId', isEqualTo: currentUser.districtId);
      }

      _taxpayerSubscription = query.snapshots().listen((snapshot) {
        if (mounted) {
          setState(() {
            _taxpayers.clear();
            for (var doc in snapshot.docs) {
              try {
                _taxpayers.add(Taxpayer.fromMap(doc.data() as Map<String, dynamic>));
              } catch (e) {
                debugPrint('Error parsing taxpayer ${doc.id}: $e');
              }
            }
            _filterTaxpayers();
            _isLoading = false;
          });
        }
      }, onError: (error) {
        if (mounted) {
          setState(() => _isLoading = false);
          _showError('Error loading taxpayers: $error');
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        _showError('Error setting up listener: $e');
      }
    }
  }

  void _filterTaxpayers() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredTaxpayers = _taxpayers.where((taxpayer) {
        final matchesSearch = taxpayer.ownerName.toLowerCase().contains(query) ||
            taxpayer.propertyNumber.toLowerCase().contains(query) ||
            taxpayer.address.toLowerCase().contains(query) ||
            taxpayer.mobileNumber.contains(query);
        
        final matchesDistrict = _selectedDistrict == null || 
            taxpayer.districtId == _selectedDistrict;
            
        final hasOutstandingBalance = taxpayer.outstandingTaxAmount > 0;
        final matchesStatus = _selectedStatus == null ||
            (_selectedStatus == 'active' && hasOutstandingBalance) ||
            (_selectedStatus == 'cleared' && !hasOutstandingBalance);
            
        return matchesSearch && matchesDistrict && matchesStatus;
      }).toList();
    });
  }

  Future<void> _deleteTaxpayer(String taxpayerId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Taxpayer'),
        content: const Text('Are you sure you want to delete this taxpayer? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
              foregroundColor: Colors.red,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        setState(() => _isLoading = true);
        
        // First, check if there are any payments for this taxpayer
        final paymentsSnapshot = await FirebaseFirestore.instance
            .collection('payments')
            .where('taxpayerId', isEqualTo: taxpayerId)
            .limit(1)
            .get();
            
        if (paymentsSnapshot.docs.isNotEmpty) {
          throw 'Cannot delete taxpayer with existing payments. Delete payments first.';
        }
        
        // Delete from Firestore
        await FirebaseFirestore.instance
            .collection('taxpayers')
            .doc(taxpayerId)
            .delete();
            
        // The listener will automatically update the UI
        _showSuccess('Taxpayer deleted successfully');
        
      } catch (e) {
        _showError('Error deleting taxpayer: $e');
      } finally {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.errorColor,
      ),
    );
  }

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.successColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final isAdmin = user?.role == 'admin';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Taxpayers'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _isLoading ? null : _loadTaxpayers,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search taxpayers...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _filterTaxpayers();
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8.0),
                  borderSide: BorderSide(color: Colors.grey[300]!),
                ),
                filled: true,
                fillColor: Colors.grey[50],
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 0.0,
                ),
              ),
            ),
          ),
          
          // Filters
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Row(
              children: [
                // District Filter
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _selectedDistrict,
                    decoration: InputDecoration(
                      labelText: 'District',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8.0),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12.0,
                        vertical: 12.0,
                      ),
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('All Districts'),
                      ),
                      const DropdownMenuItem(
                        value: '1',
                        child: Text('Central District'),
                      ),
                      const DropdownMenuItem(
                        value: '2',
                        child: Text('North District'),
                      ),
                      const DropdownMenuItem(
                        value: '3',
                        child: Text('South District'),
                      ),
                    ],
                    onChanged: (value) {
                      setState(() {
                        _selectedDistrict = value;
                        _filterTaxpayers();
                      });
                    },
                  ),
                ),
                const SizedBox(width: 12.0),
                
                // Status Filter
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _selectedStatus,
                    decoration: InputDecoration(
                      labelText: 'Status',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8.0),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12.0,
                        vertical: 12.0,
                      ),
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('All Statuses'),
                      ),
                      const DropdownMenuItem(
                        value: 'active',
                        child: Text('Active (With Balance)'),
                      ),
                      const DropdownMenuItem(
                        value: 'cleared',
                        child: Text('Cleared'),
                      ),
                    ],
                    onChanged: (value) {
                      setState(() {
                        _selectedStatus = value;
                        _filterTaxpayers();
                      });
                    },
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 8.0),
          
          // Summary Cards
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Row(
              children: [
                _buildSummaryCard(
                  'Total Taxpayers',
                  _filteredTaxpayers.length.toString(),
                  Icons.people_outline,
                  AppColors.primaryColor,
                ),
                const SizedBox(width: 8.0),
                _buildSummaryCard(
                  'Total Outstanding',
                  '\$${_calculateTotalOutstanding().toStringAsFixed(2)}',
                  Icons.money_off,
                  Colors.orange,
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 8.0),
          
          // Taxpayers List
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredTaxpayers.isEmpty
                    ? _buildEmptyState()
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 80.0),
                        itemCount: _filteredTaxpayers.length,
                        itemBuilder: (context, index) {
                          final taxpayer = _filteredTaxpayers[index];
                          return _buildTaxpayerCard(taxpayer, isAdmin);
                        },
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final result = await Navigator.pushNamed(
            context,
            AddEditTaxpayerScreen.routeName,
          );
          
          if (result == true && mounted) {
            await _loadTaxpayers();
          }
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildSummaryCard(String title, String value, IconData icon, Color color) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6.0),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8.0),
                    ),
                    child: Icon(icon, color: color, size: 20.0),
                  ),
                  const Spacer(),
                ],
              ),
              const SizedBox(height: 8.0),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 18.0,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4.0),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12.0,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTaxpayerCard(Taxpayer taxpayer, bool isAdmin) {
    final hasOutstandingBalance = taxpayer.outstandingTaxAmount > 0;
    
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
      child: ListTile(
        contentPadding: const EdgeInsets.all(12.0),
        leading: CircleAvatar(
          backgroundColor: hasOutstandingBalance 
              ? Colors.orange[100] 
              : Colors.green[100],
          child: Icon(
            hasOutstandingBalance ? Icons.warning_amber : Icons.check_circle,
            color: hasOutstandingBalance ? Colors.orange : Colors.green,
          ),
        ),
        title: Text(
          taxpayer.ownerName,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4.0),
            Text('Property: ${taxpayer.propertyNumber}'),
            Text('Mobile: ${taxpayer.mobileNumber}'),
            const SizedBox(height: 4.0),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8.0,
                    vertical: 2.0,
                  ),
                  decoration: BoxDecoration(
                    color: hasOutstandingBalance 
                        ? Colors.red[50] 
                        : Colors.green[50],
                    borderRadius: BorderRadius.circular(12.0),
                    border: Border.all(
                      color: hasOutstandingBalance 
                          ? Colors.red[100]! 
                          : Colors.green[100]!,
                    ),
                  ),
                  child: Text(
                    hasOutstandingBalance 
                        ? 'Balance: \$${taxpayer.outstandingTaxAmount.toStringAsFixed(2)}' 
                        : 'Cleared',
                    style: TextStyle(
                      color: hasOutstandingBalance ? Colors.red[700] : Colors.green[700],
                      fontSize: 12.0,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  'Last Updated: ${_formatDate(taxpayer.lastUpdated)}',
                  style: const TextStyle(
                    fontSize: 11.0,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
        onTap: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => TaxpayerDetailsScreen(taxpayer: taxpayer),
            ),
          );
          
          if (result == true && mounted) {
            await _loadTaxpayers();
          }
        },
        trailing: isAdmin
            ? PopupMenuButton<String>(
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: Text('Edit'),
                  ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      'Delete',
                      style: TextStyle(color: Colors.red),
                    ),
                  ),
                ],
                onSelected: (value) async {
                  if (value == 'edit') {
                    final result = await Navigator.pushNamed(
                      context,
                      AddEditTaxpayerScreen.routeName,
                      arguments: taxpayer,
                    );
                    
                    if (result == true && mounted) {
                      await _loadTaxpayers();
                    }
                  } else if (value == 'delete') {
                    await _deleteTaxpayer(taxpayer.id);
                  }
                },
              )
            : null,
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.people_alt_outlined,
            size: 64,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16.0),
          const Text(
            'No taxpayers found',
            style: TextStyle(
              fontSize: 18.0,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8.0),
          const Text(
            'Add a new taxpayer to get started',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24.0),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pushNamed(
                context,
                AddEditTaxpayerScreen.routeName,
              );
            },
            icon: const Icon(Icons.add),
            label: const Text('Add Taxpayer'),
          ),
        ],
      ),
    );
  }

  double _calculateTotalOutstanding() {
    return _filteredTaxpayers.fold(
      0.0,
      (sum, taxpayer) => sum + taxpayer.outstandingTaxAmount,
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }
}
