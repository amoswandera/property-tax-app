import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../auth/auth_provider.dart';
import '../services/firestore_service.dart';
import '../models/taxpayer.dart';
import '../widgets/taxpayer_card.dart';
import '../widgets/search_bar.dart';

class TaxpayerListScreen extends StatefulWidget {
  const TaxpayerListScreen({super.key});

  @override
  State<TaxpayerListScreen> createState() => _TaxpayerListScreenState();
}

class _TaxpayerListScreenState extends State<TaxpayerListScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final TextEditingController _searchController = TextEditingController();
  List<Taxpayer> _taxpayers = [];
  List<Taxpayer> _filteredTaxpayers = [];
  bool _isLoading = true;
  String _selectedFilter = 'all'; // all, paid, unpaid, partial

  @override
  void initState() {
    super.initState();
    _loadTaxpayers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadTaxpayers() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final districtId = authProvider.getDistrictId();
      
      if (districtId != null) {
        final taxpayers = await _firestoreService.getTaxpayersByDistrict(districtId);
        setState(() {
          _taxpayers = taxpayers;
          _filteredTaxpayers = taxpayers;
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No district assigned to your account'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error loading taxpayers: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _filterTaxpayers(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredTaxpayers = _taxpayers;
      } else {
        _filteredTaxpayers = _taxpayers.where((taxpayer) {
          return taxpayer.ownerName.toLowerCase().contains(query.toLowerCase()) ||
              taxpayer.propertyNumber.toLowerCase().contains(query.toLowerCase()) ||
              taxpayer.mobileNumber.contains(query);
        }).toList();
      }
    });
  }

  void _applyStatusFilter(String filter) {
    setState(() {
      _selectedFilter = filter;
      switch (filter) {
        case 'paid':
          _filteredTaxpayers = _taxpayers.where((t) => t.remainingBalance <= 0).toList();
          break;
        case 'unpaid':
          _filteredTaxpayers = _taxpayers.where((t) => t.totalPaid == 0).toList();
          break;
        case 'partial':
          _filteredTaxpayers = _taxpayers.where((t) => t.totalPaid > 0 && t.remainingBalance > 0).toList();
          break;
        default:
          _filteredTaxpayers = _taxpayers;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Search and Filter Section
        Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              CustomSearchBar(
                controller: _searchController,
                hintText: 'Search by name, property number, or mobile...',
                onChanged: _filterTaxpayers,
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    FilterChip(
                      label: const Text('All'),
                      selected: _selectedFilter == 'all',
                      onSelected: (selected) => _applyStatusFilter('all'),
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      label: const Text('Unpaid'),
                      selected: _selectedFilter == 'unpaid',
                      onSelected: (selected) => _applyStatusFilter('unpaid'),
                      backgroundColor: Colors.red.shade50,
                      selectedColor: Colors.red.shade100,
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      label: const Text('Partial'),
                      selected: _selectedFilter == 'partial',
                      onSelected: (selected) => _applyStatusFilter('partial'),
                      backgroundColor: Colors.orange.shade50,
                      selectedColor: Colors.orange.shade100,
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      label: const Text('Paid'),
                      selected: _selectedFilter == 'paid',
                      onSelected: (selected) => _applyStatusFilter('paid'),
                      backgroundColor: Colors.green.shade50,
                      selectedColor: Colors.green.shade100,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Taxpayers List
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _filteredTaxpayers.isEmpty
                  ? _buildEmptyState()
                  : RefreshIndicator(
                      onRefresh: _loadTaxpayers,
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _filteredTaxpayers.length,
                        itemBuilder: (context, index) {
                          final taxpayer = _filteredTaxpayers[index];
                          return TaxpayerCard(
                            taxpayer: taxpayer,
                            onTap: () => _navigateToTaxpayerDetails(taxpayer),
                            onPaymentTap: () => _navigateToPayment(taxpayer),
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
    
    if (_searchController.text.isNotEmpty) {
      message = 'No taxpayers found matching your search';
      icon = Icons.search_off;
    } else if (_selectedFilter != 'all') {
      message = 'No taxpayers with ${_selectedFilter} status';
      icon = Icons.filter_list_off;
    } else {
      message = 'No taxpayers registered yet';
      icon = Icons.people_outline;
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
          if (_selectedFilter == 'all' && _searchController.text.isEmpty) ...[
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => Navigator.pushNamed(context, '/add-taxpayer'),
              icon: const Icon(Icons.add),
              label: const Text('Add First Taxpayer'),
            ),
          ],
        ],
      ),
    );
  }

  void _navigateToTaxpayerDetails(Taxpayer taxpayer) {
    Navigator.pushNamed(
      context,
      '/taxpayer-details',
      arguments: taxpayer,
    );
  }

  void _navigateToPayment(Taxpayer taxpayer) {
    Navigator.pushNamed(
      context,
      '/process-payment',
      arguments: taxpayer,
    );
  }
}
