import 'package:flutter/material.dart';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:realty_soln/app/services/firestore_service.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart'; 
import 'package:geocoding/geocoding.dart';
import 'location_picker_screen.dart';

class AddPropertyScreen extends StatefulWidget {
  final String landlordId;
  final Map<String, dynamic>? initialData;
  final String? propertyId;

  const AddPropertyScreen({
    super.key, 
    required this.landlordId,
    this.initialData,
    this.propertyId,
  });

  @override
  State<AddPropertyScreen> createState() => _AddPropertyScreenState();
}

class _AddPropertyScreenState extends State<AddPropertyScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _typeController = TextEditingController();
  final TextEditingController _unitNumberController = TextEditingController(); // Flat/Unit Number
  final TextEditingController _floorNumberController = TextEditingController(); // Added
  final TextEditingController _streetNameController = TextEditingController(); // Added
  final TextEditingController _cityController = TextEditingController(); // Added
  final TextEditingController _rentController = TextEditingController(); // Added
  final TextEditingController _locationCoordinatesController = TextEditingController(); // Added
  final TextEditingController _bedroomsController = TextEditingController(); // Added
  final TextEditingController _bathroomsController = TextEditingController(); // Added
  final TextEditingController _areaController = TextEditingController(); // Added
  final List<File> _selectedImages = [];
  
  bool _isLoading = false;
  LatLng? _selectedCoordinates; // Store actual coordinates for backend

  @override
  void dispose() {
    _nameController.dispose();
    _typeController.dispose();
    _unitNumberController.dispose();
    _floorNumberController.dispose();
    _streetNameController.dispose();
    _cityController.dispose();
    _rentController.dispose();
    _locationCoordinatesController.dispose();
    _bedroomsController.dispose();
    _bathroomsController.dispose();
    _areaController.dispose();
    super.dispose();
  }

  Future<void> _addProperty() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() { _isLoading = true; });

    try {
      // Upload images if any
      List<String> imageUrls = [];
      if (_selectedImages.isNotEmpty) {
        imageUrls = await FirestoreService().uploadPropertyImages(_selectedImages);
      }

      final propertyData = {
        'name': _nameController.text.trim(),
        'type': _typeController.text.trim(),
        'unitNumber': _unitNumberController.text.trim(),
        'rentAmount': double.tryParse(_rentController.text.trim()) ?? 0.0,
        // Status typically shouldn't be reset on edit unlesslogic dictates, but keeping simple
        'status': widget.initialData != null ? widget.initialData!['status'] : 'vacant', 
        'images': imageUrls, // Logic needs to handle existing images if we support editing them
        'streetName': _streetNameController.text.trim(),
        'floorNumber': _floorNumberController.text.trim(),
        'city': _cityController.text.trim(),
        // Use hidden coordinates if available, else fall back to parsing text or empty
        'locationCoordinates': _selectedCoordinates != null 
            ? "${_selectedCoordinates!.latitude}, ${_selectedCoordinates!.longitude}"
            : _locationCoordinatesController.text.trim(),
        'bedrooms': int.tryParse(_bedroomsController.text.trim()) ?? 0,
        'bathrooms': int.tryParse(_bathroomsController.text.trim()) ?? 0,
        'area': _areaController.text.trim(), 
      };

      if (widget.propertyId != null) {
        // UPDATE MODE
        await _firestoreService.updateProperty(
          propertyId: widget.propertyId!,
          propertyData: propertyData,
        );
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Property updated successfully'), backgroundColor: Colors.green),
          );
          Navigator.pop(context); // Return to previous screen
        }
      } else {
        // CREATE MODE
        // Call the service to create the property
        final String newPropertyId = await _firestoreService.createProperty(
          landlordId: widget.landlordId,
          propertyData: propertyData,
        );
  
        if (mounted) {
          // Show success dialog with the new Property ID
          _showSuccessDialog(newPropertyId);
        }
      }

    } catch (e) {
      if (mounted) {
        // This will now print the original error from Firestore if there is one
        print("Error creating property: $e");
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to create property: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() { _isLoading = false; });
      }
    }
  }


  Future<void> _pickImages(ImageSource source) async {
    try {
      if (source == ImageSource.gallery) {
        final List<XFile> pickedFiles = await ImagePicker().pickMultiImage();
        if (pickedFiles.isNotEmpty) {
          setState(() {
            _selectedImages.addAll(pickedFiles.map((file) => File(file.path)));
          });
        }
      } else {
        final XFile? pickedFile = await ImagePicker().pickImage(source: source);
        if (pickedFile != null) {
          setState(() {
            _selectedImages.add(File(pickedFile.path));
          });
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error picking images: $e')),
        );
      }
    }
  }

  void _showImageSourceDialog() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Select Image Source',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildSourceOption(
                    icon: Icons.camera_alt_rounded,
                    label: 'Camera',
                    onTap: () {
                      Navigator.pop(context);
                      _pickImages(ImageSource.camera);
                    },
                  ),
                  _buildSourceOption(
                    icon: Icons.photo_library_rounded,
                    label: 'Gallery',
                    onTap: () {
                      Navigator.pop(context);
                      _pickImages(ImageSource.gallery);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSourceOption({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: Theme.of(context).colorScheme.primary, size: 30),
            ),
            const SizedBox(height: 8),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  void _removeImage(int index) {
    setState(() {
      _selectedImages.removeAt(index);
    });
  }

  Future<void> _openLocationPicker() async {
    // Navigate to map picker
    final LatLng? result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const LocationPickerScreen()),
    );

    if (result != null) {
      if (mounted) {
        setState(() {
          _selectedCoordinates = result;
          // Show temporary loading text while geocoding
          _locationCoordinatesController.text = "Fetching address...";
        });

        try {
          List<Placemark> placemarks = await placemarkFromCoordinates(result.latitude, result.longitude);
          if (placemarks.isNotEmpty && mounted) {
            Placemark place = placemarks[0];
            // Format: Street, SubLocality, Locality
            String address = [
               place.street,
               place.subLocality,
               place.locality
            ].where((element) => element != null && element.isNotEmpty).join(', ');
            
            if (address.isEmpty) address = "${result.latitude}, ${result.longitude}";

            setState(() {
              _locationCoordinatesController.text = address;
              
              // Auto-fill other fields if they are empty
              if (_streetNameController.text.isEmpty && place.street != null) {
                _streetNameController.text = place.street!;
              }
              if (_cityController.text.isEmpty && place.locality != null) {
                _cityController.text = place.locality!;
              }
            });
          }
        } catch (e) {
          // Fallback to coordinates if geocoding fails
          if (mounted) {
            setState(() {
               _locationCoordinatesController.text = "${result.latitude}, ${result.longitude}";
            });
          }
        }
      }
    }
  }

  void _showSuccessDialog(String propertyId) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Property Created Successfully!'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Share this ID with your admin to link new tenants:'),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(child: Text(propertyId, style: Theme.of(context).textTheme.titleMedium, overflow: TextOverflow.ellipsis)),
                  IconButton(
                    icon: const Icon(Icons.copy),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: propertyId));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Property ID copied to clipboard!')),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop(); // Close the dialog
              Navigator.of(context).pop(); // Go back from AddPropertyScreen
            },
            child: const Text('DONE'),
          ),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialData != null) {
      final data = widget.initialData!;
      _nameController.text = data['name'] ?? '';
      _typeController.text = data['type'] ?? '';
      _unitNumberController.text = data['unitNumber'] ?? '';
      _floorNumberController.text = data['floorNumber'] ?? '';
      _streetNameController.text = data['streetName'] ?? '';
      _cityController.text = data['city'] ?? '';
      _rentController.text = (data['rent'] ?? data['rentAmount'])?.toString() ?? '';
      _locationCoordinatesController.text = data['locationCoordinates'] ?? (data['address'] ?? '');
      _bedroomsController.text = (data['bedrooms'] ?? '').toString();
      _bathroomsController.text = (data['bathrooms'] ?? '').toString();
      _areaController.text = data['area'] ?? '';
      
      
      // Images: Pre-filling images requires downloading or logical handling. 
      // For MVP, we might skip existing images display in the *picker* or show them separately.
      // Currently the picker only shows _selectedImages (Local Files). 
      // Handling existing URLs needs a bit more work in UI, but this covers text fields.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.propertyId != null ? 'Edit Property' : 'Add New Property')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(10.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(hintText: 'Property Name / Building'),
                validator: (value) => (value == null || value.isEmpty) ? 'Please enter a name.' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _typeController,
                decoration: const InputDecoration(hintText: 'Property Type (e.g., Apartment, Villa)'),
                validator: (value) => (value == null || value.isEmpty) ? 'Please enter a type.' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _unitNumberController,
                decoration: const InputDecoration(hintText: 'Unit / Flat Number'),
                validator: (value) => (value == null || value.isEmpty) ? 'Please enter a unit number.' : null,
              ),
              const SizedBox(height: 16),
              
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _bedroomsController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(hintText: 'Bedrooms (e.g. 2)'),
                      validator: (value) => (value == null || value.isEmpty) ? 'Required' : null,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextFormField(
                      controller: _bathroomsController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(hintText: 'Bathrooms (e.g. 2)'),
                      validator: (value) => (value == null || value.isEmpty) ? 'Required' : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _areaController,
                decoration: const InputDecoration(hintText: 'Unit Size (e.g. 1200 sqft)'),
                validator: (value) => (value == null || value.isEmpty) ? 'Please enter unit size' : null,
              ),
              const SizedBox(height: 16),
              
              // New Location Fields
              TextFormField(
                controller: _floorNumberController,
                decoration: const InputDecoration(hintText: 'Floor Number (e.g., 5th Floor)'),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _streetNameController,
                decoration: const InputDecoration(hintText: 'Street Name'),
                validator: (value) => (value == null || value.isEmpty) ? 'Please enter the street name.' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _cityController,
                decoration: const InputDecoration(hintText: 'City / Area'),
                validator: (value) => (value == null || value.isEmpty) ? 'Please enter the city.' : null,
              ),
              const SizedBox(height: 16),
              
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _locationCoordinatesController,
                      readOnly: true,
                      decoration: const InputDecoration(
                        hintText: 'Location Address',
                        prefixIcon: Icon(Icons.location_on),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: _openLocationPicker,
                    icon: const Icon(Icons.map_rounded),
                    label: const Text('Pick on Map'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _rentController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(hintText: 'Annual Rent Amount (AED)'),
                validator: (value) => (value == null || value.isEmpty) ? 'Please enter the rent amount.' : null,
              ),
              const SizedBox(height: 16),
              const SizedBox(height: 24),
              
              // Image Picker Section
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Property Images',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 100,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _selectedImages.length + 1,
                  separatorBuilder: (context, index) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return InkWell(
                        onTap: _showImageSourceDialog,
                        child: Container(
                          width: 100,
                          height: 100,
                          decoration: BoxDecoration(
                            color: Colors.grey[200],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey[400]!),
                          ),
                          child: const Icon(Icons.add_a_photo, size: 32, color: Colors.grey),
                        ),
                      );
                    }
                    
                    final imageFile = _selectedImages[index - 1];
                    return Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(
                            imageFile,
                            width: 100,
                            height: 100,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: InkWell(
                            onTap: () => _removeImage(index - 1),
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                color: Colors.black54,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.close, size: 16, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: _isLoading ? null : _addProperty,
                child: _isLoading
                    ? const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
                    : const Text('SAVE PROPERTY'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}