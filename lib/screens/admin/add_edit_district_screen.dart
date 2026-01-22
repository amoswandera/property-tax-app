import 'package:flutter/material.dart';
import 'package:property_tax_app/constants/app_constants.dart';
import 'package:property_tax_app/models/district.dart';
import 'package:property_tax_app/widgets/custom_text_field.dart';

class AddEditDistrictScreen extends StatefulWidget {
  static const String routeName = '/admin/districts/add';

  const AddEditDistrictScreen({Key? key}) : super(key: key);

  @override
  State<AddEditDistrictScreen> createState() => _AddEditDistrictScreenState();
}

class _AddEditDistrictScreenState extends State<AddEditDistrictScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _codeController = TextEditingController();
  final _descriptionController = TextEditingController();
  
  bool _isEditMode = false;
  bool _isLoading = false;
  bool _isActive = true;
  String? _districtId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    
    // Check if we're in edit mode
    final district = ModalRoute.of(context)!.settings.arguments as District?;
    if (district != null) {
      _isEditMode = true;
      _districtId = district.id;
      _nameController.text = district.name;
      _codeController.text = district.code;
      _descriptionController.text = district.description;
      _isActive = district.isActive;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _saveDistrict() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final district = District(
        id: _districtId ?? DateTime.now().millisecondsSinceEpoch.toString(),
        name: _nameController.text.trim(),
        code: _codeController.text.trim().toUpperCase(),
        description: _descriptionController.text.trim(),
        isActive: _isActive,
        createdAt: _isEditMode ? DateTime.now() : DateTime.now(),
      );

      // TODO: Save to Firestore
      await Future.delayed(const Duration(seconds: 1));
      
      if (mounted) {
        Navigator.pop(context, true); // Return success
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving district: $e'),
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
        title: Text(_isEditMode ? 'Edit District' : 'Add New District'),
        actions: [
          if (_isEditMode)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: _isLoading ? null : _confirmDelete,
              tooltip: 'Delete District',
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
                    // District Icon
                    Center(
                      child: Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          color: AppColors.primaryColor.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.location_city,
                          size: 50,
                          color: AppColors.primaryColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24.0),
                    
                    // Name Field
                    CustomTextField(
                      controller: _nameController,
                      label: 'District Name',
                      hint: 'Enter district name',
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter a district name';
                        }
                        return null;
                      },
                      prefixIcon: const Icon(Icons.location_city_outlined, 
                          color: AppColors.primaryColor),
                      textCapitalization: TextCapitalization.words,
                    ),
                    
                    const SizedBox(height: 16.0),
                    
                    // Code Field
                    CustomTextField(
                      controller: _codeController,
                      label: 'District Code',
                      hint: 'e.g., CD for Central District',
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter a district code';
                        }
                        if (value.length < 2) {
                          return 'Code must be at least 2 characters';
                        }
                        return null;
                      },
                      prefixIcon: const Icon(Icons.code_outlined, 
                          color: AppColors.primaryColor),
                      textCapitalization: TextCapitalization.characters,
                      maxLength: 5,
                    ),
                    
                    const SizedBox(height: 16.0),
                    
                    // Description Field
                    CustomTextField(
                      controller: _descriptionController,
                      label: 'Description (Optional)',
                      hint: 'Enter a brief description of the district',
                      maxLines: 3,
                      prefixIcon: const Icon(Icons.description_outlined, 
                          color: AppColors.primaryColor),
                    ),
                    
                    const SizedBox(height: 16.0),
                    
                    // Status Switch
                    Card(
                      child: SwitchListTile(
                        title: const Text('Active'),
                        subtitle: Text(
                          _isActive
                              ? 'This district is currently active'
                              : 'This district is currently inactive',
                        ),
                        value: _isActive,
                        onChanged: _isLoading
                            ? null
                            : (value) {
                                setState(() {
                                  _isActive = value;
                                });
                              },
                        secondary: Icon(
                          _isActive ? Icons.check_circle : Icons.remove_circle,
                          color: _isActive ? Colors.green : Colors.grey,
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 24.0),
                    
                    // Save Button
                    ElevatedButton(
                      onPressed: _isLoading ? null : _saveDistrict,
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
                          : Text(_isEditMode ? 'Update District' : 'Add District'),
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
        title: const Text('Delete District'),
        content: const Text(
          'Are you sure you want to delete this district? This action cannot be undone.',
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
      _deleteDistrict();
    }
  }

  Future<void> _deleteDistrict() async {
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
            content: Text('Error deleting district: $e'),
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
