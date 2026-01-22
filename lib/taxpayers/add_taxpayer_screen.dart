import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:form_field_validator/form_field_validator.dart';
import '../auth/auth_provider.dart';
import '../services/firestore_service.dart';
import '../models/taxpayer.dart';
import '../models/district.dart';

class AddTaxpayerScreen extends StatefulWidget {
  const AddTaxpayerScreen({super.key});

  @override
  State<AddTaxpayerScreen> createState() => _AddTaxpayerScreenState();
}

class _AddTaxpayerScreenState extends State<AddTaxpayerScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firestoreService = FirestoreService();
  
  final _ownerNameController = TextEditingController();
  final _propertyNumberController = TextEditingController();
  final _addressController = TextEditingController();
  final _mobileNumberController = TextEditingController();
  final _outstandingAmountController = TextEditingController();
  
  District? _selectedDistrict;
  List<District> _districts = [];
  bool _isLoading = false;
  bool _isLoadingDistricts = true;

  @override
  void initState() {
    super.initState();
    _loadDistricts();
  }

  @override
  void dispose() {
    _ownerNameController.dispose();
    _propertyNumberController.dispose();
    _addressController.dispose();
    _mobileNumberController.dispose();
    _outstandingAmountController.dispose();
    super.dispose();
  }

  Future<void> _loadDistricts() async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      List<District> districts;
      
      if (authProvider.isCollector()) {
        // Collector: Only show their assigned district
        final districtId = authProvider.getDistrictId();
        if (districtId != null) {
          final district = await _firestoreService.getDistrict(districtId);
          if (district != null) {
            districts = [district];
            _selectedDistrict = district; // Auto-select for collectors
          } else {
            districts = [];
          }
        } else {
          districts = [];
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('You are not assigned to any district'),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
      } else {
        // Admin: Show all districts
        districts = await _firestoreService.getAllDistricts();
      }
      
      setState(() {
        _districts = districts;
        _isLoadingDistricts = false;
      });
    } catch (e) {
      setState(() {
        _isLoadingDistricts = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error loading districts: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _saveTaxpayer() async {
    if (!_formKey.currentState!.validate()) return;
    
    if (_selectedDistrict == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a district'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      
      final taxpayer = Taxpayer(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        ownerName: _ownerNameController.text.trim(),
        propertyNumber: _propertyNumberController.text.trim(),
        address: _addressController.text.trim(),
        mobileNumber: _mobileNumberController.text.trim(),
        districtId: _selectedDistrict!.id,
        outstandingTaxAmount: double.parse(_outstandingAmountController.text),
        createdAt: DateTime.now(),
        lastUpdated: DateTime.now(),
        createdBy: authProvider.currentUser!.uid,
      );

      await _firestoreService.createTaxpayer(taxpayer);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Taxpayer registered successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving taxpayer: $e'),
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
        title: const Text('Register Taxpayer'),
        actions: [
          TextButton(
            onPressed: _isLoading ? null : _saveTaxpayer,
            child: _isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : const Text('Save'),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Personal Information Section
              _buildSectionHeader('Personal Information'),
              const SizedBox(height: 12),
              
              TextFormField(
                controller: _ownerNameController,
                decoration: const InputDecoration(
                  labelText: 'Owner Name *',
                  prefixIcon: Icon(Icons.person),
                ),
                validator: RequiredValidator(errorText: 'Owner name is required'),
              ),
              const SizedBox(height: 16),
              
              TextFormField(
                controller: _mobileNumberController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Mobile Number *',
                  prefixIcon: Icon(Icons.phone),
                ),
                validator: MultiValidator([
                  RequiredValidator(errorText: 'Mobile number is required'),
                  PatternValidator(
                    r'^[0-9]{10}$',
                    errorText: 'Please enter a valid 10-digit mobile number',
                  ),
                ]),
              ),
              const SizedBox(height: 24),

              // Property Information Section
              _buildSectionHeader('Property Information'),
              const SizedBox(height: 12),
              
              TextFormField(
                controller: _propertyNumberController,
                decoration: const InputDecoration(
                  labelText: 'Property Number *',
                  prefixIcon: Icon(Icons.home),
                ),
                validator: RequiredValidator(errorText: 'Property number is required'),
              ),
              const SizedBox(height: 16),
              
              TextFormField(
                controller: _addressController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Address *',
                  prefixIcon: Icon(Icons.location_on),
                  alignLabelWithHint: true,
                ),
                validator: RequiredValidator(errorText: 'Address is required'),
              ),
              const SizedBox(height: 24),

              // District Section
              _buildSectionHeader('District Assignment'),
              const SizedBox(height: 12),
              
              Consumer<AuthProvider>(
                builder: (context, authProvider, child) {
                  if (authProvider.isCollector()) {
                    // Collector: Show assigned district (read-only)
                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.location_city, color: Colors.grey),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Assigned District',
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Colors.grey[600],
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _selectedDistrict?.name ?? 'Not assigned',
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  } else {
                    // Admin: Show district dropdown
                    return _isLoadingDistricts
                        ? const Center(child: CircularProgressIndicator())
                        : DropdownButtonFormField<District>(
                            value: _selectedDistrict,
                            decoration: const InputDecoration(
                              labelText: 'District *',
                              prefixIcon: Icon(Icons.location_city),
                            ),
                            items: _districts.map((district) {
                              return DropdownMenuItem(
                                value: district,
                                child: Text('${district.name} (${district.code})'),
                              );
                            }).toList(),
                            onChanged: (value) {
                              setState(() {
                                _selectedDistrict = value;
                              });
                            },
                            validator: (value) {
                              if (value == null) {
                                return 'Please select a district';
                              }
                              return null;
                            },
                          );
                  },
              ),
              const SizedBox(height: 24),

              // Tax Information Section
              _buildSectionHeader('Tax Information'),
              const SizedBox(height: 12),
              
              TextFormField(
                controller: _outstandingAmountController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Outstanding Tax Amount (₹) *',
                  prefixIcon: Icon(Icons.currency_rupee),
                ),
                validator: MultiValidator([
                  RequiredValidator(errorText: 'Outstanding amount is required'),
                  PatternValidator(
                    r'^\d+(\.\d{1,2})?$',
                    errorText: 'Please enter a valid amount',
                  ),
                ]),
              ),
              const SizedBox(height: 32),

              // Save Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _saveTaxpayer,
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
                            Text('Saving...'),
                          ],
                        )
                      : const Text('Register Taxpayer'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}
