import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:property_tax_app/constants/app_constants.dart';
import 'package:property_tax_app/models/district.dart';
import 'package:property_tax_app/screens/admin/add_edit_district_screen.dart';

class DistrictsScreen extends StatefulWidget {
  static const String routeName = '/admin/districts';

  const DistrictsScreen({Key? key}) : super(key: key);

  @override
  State<DistrictsScreen> createState() => _DistrictsScreenState();
}

class _DistrictsScreenState extends State<DistrictsScreen> {
  bool _isLoading = false;
  final List<District> _districts = [];
  final TextEditingController _searchController = TextEditingController();
  List<District> _filteredDistricts = [];

  @override
  void initState() {
    super.initState();
    _loadDistricts();
    _searchController.addListener(_filterDistricts);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadDistricts() async {
    setState(() => _isLoading = true);
    
    try {
      // TODO: Replace with actual data fetching from Firestore
      await Future.delayed(const Duration(seconds: 1));
      
      // Mock data - replace with actual data from Firestore
      final mockDistricts = [
        District(
          id: '1',
          name: 'Central District',
          code: 'CD',
          description: 'Central business district area',
          isActive: true,
          createdAt: DateTime.now().subtract(const Duration(days: 30)),
        ),
        District(
          id: '2',
          name: 'North District',
          code: 'ND',
          description: 'Northern residential area',
          isActive: true,
          createdAt: DateTime.now().subtract(const Duration(days: 25)),
        ),
        District(
          id: '3',
          name: 'South District',
          code: 'SD',
          description: 'Southern commercial area',
          isActive: false,
          createdAt: DateTime.now().subtract(const Duration(days: 20)),
        ),
      ];
      
      if (mounted) {
        setState(() {
          _districts.addAll(mockDistricts);
          _filteredDistricts = List.from(_districts);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading districts: $e'),
            backgroundColor: AppColors.errorColor,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _filterDistricts() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredDistricts = _districts.where((district) {
        return district.name.toLowerCase().contains(query) ||
            district.code.toLowerCase().contains(query) ||
            district.description.toLowerCase().contains(query);
      }).toList();
    });
  }

  Future<void> _toggleDistrictStatus(District district) async {
    try {
      // TODO: Implement status toggle in Firestore
      setState(() {
        final index = _districts.indexWhere((d) => d.id == district.id);
        if (index != -1) {
          _districts[index] = _districts[index].copyWith(
            isActive: !_districts[index].isActive,
          );
          _filterDistricts();
        }
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${district.name} ${district.isActive ? 'deactivated' : 'activated'} successfully'),
            backgroundColor: AppColors.successColor,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating district: $e'),
            backgroundColor: AppColors.errorColor,
          ),
        );
      }
    }
  }

  Future<void> _deleteDistrict(String districtId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete District'),
        content: const Text('Are you sure you want to delete this district? This action cannot be undone.'),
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

    if (confirmed == true) {
      try {
        // TODO: Implement delete in Firestore
        setState(() {
          _districts.removeWhere((d) => d.id == districtId);
          _filterDistricts();
        });
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('District deleted successfully'),
              backgroundColor: AppColors.successColor,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error deleting district: $e'),
              backgroundColor: AppColors.errorColor,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Districts'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _isLoading ? null : _loadDistricts,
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
                hintText: 'Search districts...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _filterDistricts();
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
          
          // Status Filter Chips
          SizedBox(
            height: 50,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              children: [
                _buildFilterChip('All', () {}),
                const SizedBox(width: 8.0),
                _buildFilterChip('Active', () {}),
                const SizedBox(width: 8.0),
                _buildFilterChip('Inactive', () {}),
              ],
            ),
          ),
          
          // Districts List
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredDistricts.isEmpty
                    ? _buildEmptyState()
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 80.0),
                        itemCount: _filteredDistricts.length,
                        itemBuilder: (context, index) {
                          final district = _filteredDistricts[index];
                          return _buildDistrictCard(district);
                        },
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final result = await Navigator.pushNamed(
            context,
            AddEditDistrictScreen.routeName,
          );
          
          if (result == true && mounted) {
            _loadDistricts();
          }
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildFilterChip(String label, VoidCallback onTap) {
    return FilterChip(
      label: Text(label),
      onSelected: (_) => onTap(),
      backgroundColor: Colors.grey[200],
      selectedColor: AppColors.primaryColor.withOpacity(0.2),
      labelStyle: TextStyle(
        color: label == 'All' ? AppColors.primaryColor : null,
        fontWeight: label == 'All' ? FontWeight.bold : FontWeight.normal,
      ),
    );
  }

  Widget _buildDistrictCard(District district) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16.0),
        leading: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: district.isActive 
                ? AppColors.primaryColor.withOpacity(0.1) 
                : Colors.grey[200],
            borderRadius: BorderRadius.circular(8.0),
          ),
          child: Icon(
            Icons.location_city,
            color: district.isActive ? AppColors.primaryColor : Colors.grey,
            size: 30,
          ),
        ),
        title: Text(
          district.name,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4.0),
            Text('Code: ${district.code}'),
            if (district.description.isNotEmpty) ...[
              const SizedBox(height: 4.0),
              Text(
                district.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ],
            const SizedBox(height: 8.0),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8.0,
                    vertical: 4.0,
                  ),
                  decoration: BoxDecoration(
                    color: district.isActive ? Colors.green[50] : Colors.orange[50],
                    borderRadius: BorderRadius.circular(12.0),
                    border: Border.all(
                      color: district.isActive ? Colors.green[100]! : Colors.orange[100]!,
                    ),
                  ),
                  child: Text(
                    district.isActive ? 'Active' : 'Inactive',
                    style: TextStyle(
                      color: district.isActive ? Colors.green[700] : Colors.orange[700],
                      fontSize: 12.0,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  'Created: ${_formatDate(district.createdAt)}',
                  style: const TextStyle(
                    fontSize: 12.0,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
        trailing: PopupMenuButton<String>(
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'edit',
              child: Text('Edit'),
            ),
            PopupMenuItem(
              value: 'toggle_status',
              child: Text(
                district.isActive ? 'Deactivate' : 'Activate',
                style: TextStyle(
                  color: district.isActive ? Colors.red : Colors.green,
                ),
              ),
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
            switch (value) {
              case 'edit':
                final result = await Navigator.pushNamed(
                  context,
                  AddEditDistrictScreen.routeName,
                  arguments: district,
                );
                
                if (result == true && mounted) {
                  _loadDistricts();
                }
                break;
                
              case 'toggle_status':
                await _toggleDistrictStatus(district);
                break;
                
              case 'delete':
                await _deleteDistrict(district.id);
                break;
            }
          },
        ),
        onTap: () {
          // Show district details
          // Navigator.pushNamed(
          //   context,
          //   '/admin/districts/${district.id}',
          // );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.location_off,
            size: 64,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16.0),
          const Text(
            'No districts found',
            style: TextStyle(
              fontSize: 18.0,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8.0),
          const Text(
            'Add a new district to get started',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24.0),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pushNamed(
                context,
                AddEditDistrictScreen.routeName,
              );
            },
            icon: const Icon(Icons.add),
            label: const Text('Add District'),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }
}
