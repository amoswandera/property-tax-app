import 'package:flutter/material.dart';
import 'package:property_tax_app/constants/app_constants.dart';
import 'package:property_tax_app/models/taxpayer.dart';
import 'package:property_tax_app/widgets/custom_text_field.dart';

class AddEditTaxpayerScreen extends StatefulWidget {
  static const String routeName = '/taxpayers/add';

  const AddEditTaxpayerScreen({Key? key}) : super(key: key);

  @override
  State<AddEditTaxpayerScreen> createState() => _AddEditTaxpayerScreenState();
}

class _AddEditTaxpayerScreenState extends State<AddEditTaxpayerScreen> {
  final _formKey = GlobalKey<FormState>();
  final _ownerNameController = TextEditingController();
  final _propertyNumberController = TextEditingController();
  final _addressController = TextEditingController();
  final _mobileNumberController = TextEditingController();
  final _outstandingTaxController = TextEditingController();
  
  bool _isEditMode = false;
  bool _isLoading = false;
  String? _districtId;
  String? _taxpayerId;
  final List<Map<String, dynamic>> _districts = [
    {'id': '1', 'name': 'Central District'},
    {'id': '2', 'name': 'North District'},
    {'id': '3', 'name': 'South District'},
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    
    // Check if we're in edit mode
    final taxpayer = ModalRoute.of(context)!.settings.arguments as Taxpayer?;
    if (taxpayer != null) {
      _isEditMode = true;
      _taxpayerId = taxpayer.id;
      _ownerNameController.text = taxpayer.ownerName;
      _propertyNumberController.text = taxpayer.propertyNumber;
      _addressController.text = taxpayer.address;
      _mobileNumberController.text = taxpayer.mobileNumber;
      _outstandingTaxController.text = taxpayer.outstandingTaxAmount.toStringAsFixed(2);
      _districtId = taxpayer.districtId;
    } else {
      // Default district for new taxpayers
      _districtId = _districts.isNotEmpty ? _districts[0]['id'] : null;
    }
  }

  @override
  void dispose() {
    _ownerNameController.dispose();
    _propertyNumberController.dispose();
    _addressController.dispose();
    _mobileNumberController.dispose();
    _outstandingTaxController.dispose();
    super.dispose();
  }

  Future<void> _saveTaxpayer() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final taxpayer = Taxpayer(
        id: _taxpayerId ?? DateTime.now().millisecondsSinceEpoch.toString(),
        ownerName: _ownerNameController.text.trim(),
        propertyNumber: _propertyNumberController.text.trim(),
        address: _addressController.text.trim(),
        mobileNumber: _mobileNumberController.text.trim(),
        districtId: _districtId!,
        outstandingTaxAmount: double.tryParse(_outstandingTaxController.text) ?? 0.0,
        totalPaid: 0.0, // Will be updated based on payments
        lastUpdated: DateTime.now(),
        createdAt: _isEditMode ? DateTime.now() : DateTime.now(),
        createdBy: 'current_user_id', // TODO: Get current user ID
      );

      // TODO: Save to Firestore
      await Future.delayed(const Duration(seconds: 1));
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Taxpayer saved successfully'),
            backgroundColor: AppColors.successColor,
          ),
        );
        Navigator.pop(context, true); // Return success
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving taxpayer: $e'),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditMode ? 'Edit Taxpayer' : 'Add New Taxpayer'),
        actions: [
          if (_isEditMode)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: _isLoading ? null : _confirmDelete,
              tooltip: 'Delete Taxpayer',
            ),
        ],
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
                    // Owner Photo/Icon
                    Center(
                      child: Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          color: AppColors.primaryColor.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.person_outline,
                          size: 50,
                          color: AppColors.primaryColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24.0),
                    
                    // Owner Name
                    CustomTextField(
                      controller: _ownerNameController,
                      label: 'Owner Name',
                      hint: 'Enter owner full name',
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter owner name';
                        }
                        return null;
                      },
                      prefixIcon: const Icon(Icons.person_outline, 
                          color: AppColors.primaryColor),
                      textCapitalization: TextCapitalization.words,
                    ),
                    
                    const SizedBox(height: 16.0),
                    
                    // Property Number
                    CustomTextField(
                      controller: _propertyNumberController,
                      label: 'Property Number',
                      hint: 'Enter property number',
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter property number';
                        }
                        return null;
                      },
                      prefixIcon: const Icon(Icons.numbers_outlined, 
                          color: AppColors.primaryColor),
                      textCapitalization: TextCapitalization.characters,
                    ),
                    
                    const SizedBox(height: 16.0),
                    
                    // Address
                    CustomTextField(
                      controller: _addressController,
                      label: 'Property Address',
                      hint: 'Enter full property address',
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter property address';
                        }
                        return null;
                      },
                      prefixIcon: const Icon(Icons.location_on_outlined, 
                          color: AppColors.primaryColor),
                      maxLines: 2,
                    ),
                    
                    const SizedBox(height: 16.0),
                    
                    // Mobile Number
                    CustomTextField(
                      controller: _mobileNumberController,
                      label: 'Mobile Number',
                      hint: 'Enter mobile number',
                      keyboardType: TextInputType.phone,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter mobile number';
                        }
                        // Simple phone number validation
                        if (!RegExp(r'^\+?[0-9]{10,15}$').hasMatch(value)) {
                          return 'Please enter a valid mobile number';
                        }
                        return null;
                      },
                      prefixIcon: const Icon(Icons.phone_android_outlined, 
                          color: AppColors.primaryColor),
                    ),
                    
                    const SizedBox(height: 16.0),
                    
                    // District Dropdown
                    DropdownButtonFormField<String>(
                      value: _districtId,
                      decoration: const InputDecoration(
                        labelText: 'District',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.location_city_outlined, 
                            color: AppColors.primaryColor),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12.0,
                          vertical: 12.0,
                        ),
                      ),
                      items: _districts.map((district) {
                        return DropdownMenuItem(
                          value: district['id'],
                          child: Text(district['name']),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() {
                          _districtId = value;
                        });
                      },
                      validator: (value) {
                        if (value == null) {
                          return 'Please select a district';
                        }
                        return null;
                      },
                    ),
                    
                    const SizedBox(height: 16.0),
                    
                    // Outstanding Tax Amount
                    CustomTextField(
                      controller: _outstandingTaxController,
                      label: 'Outstanding Tax Amount',
                      hint: '0.00',
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter outstanding amount';
                        }
                        final amount = double.tryParse(value);
                        if (amount == null || amount < 0) {
                          return 'Please enter a valid amount';
                        }
                        return null;
                      },
                      prefixIcon: const Icon(Icons.attach_money_outlined, 
                          color: AppColors.primaryColor),
                      enabled: !_isEditMode, // Disable editing after creation
                    ),
                    
                    const SizedBox(height: 32.0),
                    
                    // Save Button
                    ElevatedButton(
                      onPressed: _isLoading ? null : _saveTaxpayer,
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
                          : Text(_isEditMode ? 'Update Taxpayer' : 'Add Taxpayer'),
                    ),
                    
                    if (!_isEditMode) ...[
                      const SizedBox(height: 16.0),
                      // Cancel Button (only when adding new)
                      OutlinedButton(
                        onPressed: _isLoading
                            ? null
                            : () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16.0),
                          side: const BorderSide(color: AppColors.primaryColor),
                        ),
                        child: const Text('Cancel'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Taxpayer'),
        content: const Text(
          'Are you sure you want to delete this taxpayer? This action cannot be undone.',
        ),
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
      await _deleteTaxpayer();
    }
  }

  Future<void> _deleteTaxpayer() async {
    if (_taxpayerId == null) {
      Navigator.pop(context);
      return;
    }

    setState(() => _isLoading = true);
    
    try {
      // TODO: Delete from Firestore
      await Future.delayed(const Duration(seconds: 1));
      
      if (mounted) {
        Navigator.pop(context, true); // Return success
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error deleting taxpayer: $e'),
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
}
