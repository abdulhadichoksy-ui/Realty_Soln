import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:realty_soln/app/services/firestore_service.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:realty_soln/presentation/widgets/profile_header.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';

class DocumentsScreen extends StatefulWidget {
  final Map<String, dynamic> userData;
  final FirestoreService firestoreService;
  final String? selectedLandlordId;

  const DocumentsScreen({
    super.key,
    required this.userData,
    required this.firestoreService,
    this.targetUserId,
    this.targetUserName,
    this.targetUserRole,
    this.selectedLandlordId,
  });

  final String? targetUserId;
  final String? targetUserName;
  final String? targetUserRole;

  @override
  State<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends State<DocumentsScreen> with AutomaticKeepAliveClientMixin, SingleTickerProviderStateMixin {
  @override
  bool get wantKeepAlive => true;

  bool _isUploading = false;
  late TabController _tabController;
  int _currentTabIndex = 0;
  
  // Admin Search State
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _searchResults = [];
  bool _isSearching = false;

  // New Upload State
  final ImagePicker _picker = ImagePicker();
  final List<File> _selectedImages = [];
  String _customCategoryName = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) {
        setState(() {
          _currentTabIndex = _tabController.index;
        });
      }
    });

    // If Admin and no target user selected, load initial users or wait for search
    if (widget.userData['role'] == 'Admin' && widget.targetUserId == null) {
      _loadAllUsers();
    }
  }

  Future<void> _loadAllUsers() async {
    setState(() => _isSearching = true);
    final users = await widget.firestoreService.searchUsers(''); // Empty query returns some users
    if (mounted) {
      // If empty query returns nothing in service, we might want to fetch all. 
      // But let's assume service handles it or we rely on search.
      // For a better UX, let's fetch 'all' if query is empty text.
      if (users.isEmpty) {
         // Fallback to searching a common letter or just list first 50
         final all = await widget.firestoreService.searchUsers('a'); 
         setState(() {
           _searchResults = all;
           _isSearching = false;
         });
      } else {
         setState(() {
            _searchResults = users;
             _isSearching = false;
         });
      }
    }
  }

  Future<void> _performSearch(String query) async {
    setState(() => _isSearching = true);
    final results = await widget.firestoreService.searchUsers(query);
    if (mounted) {
      setState(() {
        _searchResults = results;
        _isSearching = false;
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadDocument() async {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(32),
            topRight: Radius.circular(32),
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              "Select Source",
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildSourceOption(
                  icon: Icons.camera_alt_rounded,
                  label: 'Camera',
                  onTap: () {
                    Navigator.pop(context);
                    _handleImagePick(ImageSource.camera);
                  },
                ),
                _buildSourceOption(
                  icon: Icons.photo_library_rounded,
                  label: 'Gallery',
                  onTap: () {
                    Navigator.pop(context);
                    _handleImagePick(ImageSource.gallery);
                  },
                ),
                _buildSourceOption(
                  icon: Icons.insert_drive_file_rounded,
                  label: 'Files',
                  onTap: () {
                    Navigator.pop(context);
                    _handleFilePick();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSourceOption({required IconData icon, required String label, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Theme.of(context).colorScheme.primary, size: 32),
          ),
          const SizedBox(height: 8),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Future<void> _handleImagePick(ImageSource source) async {
    try {
      if (source == ImageSource.gallery) {
        final List<XFile> images = await _picker.pickMultiImage();
        if (images.isNotEmpty) {
          setState(() {
            _selectedImages.addAll(images.map((x) => File(x.path)));
          });
          _showImagePreviewDialog();
        }
      } else {
        final XFile? image = await _picker.pickImage(source: source);
        if (image != null) {
          setState(() {
            _selectedImages.add(File(image.path));
          });
          _showImagePreviewDialog();
        }
      }
    } catch (e) {
      print('Error picking image: $e');
    }
  }

  Future<void> _handleFilePick() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'doc', 'docx', 'png', 'jpg', 'jpeg'],
    );

    if (result != null) {
      final file = File(result.files.single.path!);
      final fileName = result.files.single.name;
      _finalizeUpload(file, fileName);
    }
  }

  void _showImagePreviewDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Scaffold(
          backgroundColor: Colors.black.withOpacity(0.9),
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.close, color: Colors.white),
              onPressed: () {
                setState(() => _selectedImages.clear());
                Navigator.pop(context);
              },
            ),
            title: Text(
              "${_selectedImages.length} Page(s)",
              style: const TextStyle(color: Colors.white),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  _processImages();
                },
                child: const Text("Next", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
              ),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: _selectedImages.length,
                  itemBuilder: (context, index) {
                    return Container(
                      width: MediaQuery.of(context).size.width * 0.8,
                      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 20),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        image: DecorationImage(
                          image: FileImage(_selectedImages[index]),
                          fit: BoxFit.contain,
                        ),
                      ),
                      child: Stack(
                        children: [
                          Positioned(
                            top: 10,
                            right: 10,
                            child: IconButton(
                              icon: const Icon(Icons.remove_circle, color: Colors.red, size: 30),
                              onPressed: () {
                                setDialogState(() {
                                  _selectedImages.removeAt(index);
                                });
                                setState(() {});
                                if (_selectedImages.isEmpty) {
                                  Navigator.pop(context);
                                }
                              },
                            ),
                          ),
                          Positioned(
                            bottom: 20,
                            left: 0,
                            right: 0,
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.black54,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  "Page ${index + 1}",
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Container(
                padding: const EdgeInsets.all(24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () async {
                        final XFile? image = await _picker.pickImage(source: ImageSource.camera);
                        if (image != null) {
                          setDialogState(() {
                            _selectedImages.add(File(image.path));
                          });
                          setState(() {});
                        }
                      },
                      icon: const Icon(Icons.add_a_photo_rounded),
                      label: const Text("Add Page"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.black,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _processImages() async {
    if (_selectedImages.isEmpty) return;

    final String? format = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Save As"),
        content: const Text("Choose the format for your document."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, 'jpg'), child: const Text("JPG")),
          TextButton(onPressed: () => Navigator.pop(context, 'pdf'), child: const Text("PDF")),
        ],
      ),
    );

    if (format == null) return;

    if (!mounted) return;
    setState(() => _isUploading = true);

    try {
      File finalFile;
      String fileName;

      if (format == 'pdf' || _selectedImages.length > 1) {
        finalFile = await _generatePdfFromImages();
        fileName = "document_${DateTime.now().millisecondsSinceEpoch}.pdf";
      } else {
        finalFile = _selectedImages.first;
        fileName = "document_${DateTime.now().millisecondsSinceEpoch}.jpg";
      }

      final String? category = await _showCategorySelection();
      if (category != null) {
        await _finalizeUpload(finalFile, fileName, category: category);
      }
    } catch (e) {
      print('Error processing images: $e');
      if (mounted) {
        setState(() => _isUploading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      setState(() => _selectedImages.clear());
    }
  }

  Future<File> _generatePdfFromImages() async {
    final pdf = pw.Document();

    for (var imageFile in _selectedImages) {
      final image = pw.MemoryImage(imageFile.readAsBytesSync());
      pdf.addPage(
        pw.Page(
          build: (pw.Context context) {
            return pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain));
          },
        ),
      );
    }

    final output = await getTemporaryDirectory();
    final file = File("${output.path}/merged_document_${DateTime.now().millisecondsSinceEpoch}.pdf");
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  Future<void> _finalizeUpload(File file, String fileName, {String? category}) async {
    if (!mounted) return;
    setState(() => _isUploading = true);

    try {
      final String finalCategory = category ?? (await _showCategorySelection() ?? 'Other');
      
      String tenantId = '';
      String landlordId = '';
      String vendorId = '';

      // Determine correct role and ID based on context
      final String activeRole = (widget.targetUserId != null 
          ? (widget.targetUserRole ?? 'Tenant') 
          : (widget.userData['role'] ?? 'Tenant')).toString().toLowerCase().trim();
      
      final String activeId = widget.targetUserId ?? widget.userData['uid'];

      if (activeRole == 'landlord') {
        landlordId = activeId;
      } else if (activeRole == 'vendor') {
        vendorId = activeId;
      } else {
        // Default to Tenant
        tenantId = activeId;
        // For tenants, also link their landlord if available (mostly for user's own profile)
        if (widget.targetUserId == null) {
          landlordId = widget.selectedLandlordId ?? widget.userData['landlordId'] ?? '';
        }
      }

      await widget.firestoreService.uploadDocument(
        file: file,
        fileName: fileName,
        tenantId: tenantId,
        landlordId: landlordId,
        vendorId: vendorId,
        category: finalCategory,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Document uploaded successfully!'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Upload failed: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() { _isUploading = false; });
      }
    }
  }

  Future<String?> _showCategorySelection() async {
    String? selectedCategory;
    final TextEditingController customNameController = TextEditingController();

    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        final theme = Theme.of(context);
        final categories = [
          {'name': 'Tenancy Contract', 'icon': Icons.description_outlined},
          {'name': 'Ejari', 'icon': Icons.description_outlined},
          {'name': 'Emirates ID (EID)', 'icon': Icons.badge_outlined},
          {'name': 'Passport', 'icon': Icons.language_outlined},
          {'name': 'Trade License', 'icon': Icons.business_outlined},
          {'name': 'Receipt', 'icon': Icons.receipt_long_outlined},
          {'name': 'Other', 'icon': Icons.more_horiz_outlined},
        ];

        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(32),
                  topRight: Radius.circular(32),
                ),
              ),
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 32,
                bottom: MediaQuery.of(context).viewInsets.bottom + 32,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Document Category",
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.black,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "Select the type of document you are uploading.",
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.grey[600],
                      ),
                    ),
                    const SizedBox(height: 24),
                    
                    if (selectedCategory != 'Other') ...[
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: categories.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final category = categories[index];
                          final isSelected = selectedCategory == category['name'];
                          
                          return InkWell(
                            onTap: () {
                              if (category['name'] == 'Other') {
                                setModalState(() => selectedCategory = 'Other');
                              } else {
                                Navigator.pop(context, category['name'] as String);
                              }
                            },
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: isSelected ? theme.colorScheme.primary.withOpacity(0.05) : Colors.white,
                                border: Border.all(
                                  color: isSelected ? theme.colorScheme.primary : Colors.grey.shade200,
                                  width: isSelected ? 2 : 1,
                                ),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: theme.colorScheme.primary.withOpacity(0.1),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      category['icon'] as IconData,
                                      color: theme.colorScheme.primary,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Text(
                                    category['name'] as String,
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: isSelected ? theme.colorScheme.primary : Colors.black,
                                    ),
                                  ),
                                  const Spacer(),
                                  if (isSelected)
                                    Icon(Icons.check_circle, color: theme.colorScheme.primary)
                                  else
                                    Icon(
                                      Icons.arrow_forward_ios_rounded,
                                      size: 14,
                                      color: Colors.grey[400],
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ] else ...[
                      // "Other" Category Custom Name Input
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              IconButton(
                                icon: const Icon(Icons.arrow_back),
                                onPressed: () => setModalState(() => selectedCategory = null),
                              ),
                              const Text(
                                "Custom Document Name",
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            controller: customNameController,
                            autofocus: true,
                            decoration: InputDecoration(
                              hintText: 'e.g. Building Permit, Utility Bill',
                              filled: true,
                              fillColor: Colors.grey[100],
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: () {
                                final name = customNameController.text.trim();
                                if (name.isNotEmpty) {
                                  Navigator.pop(context, name);
                                }
                              },
                              child: const Text("Confirm"),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openDocument(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open document'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final String role = widget.userData['role'] ?? '';
    
    // Determine the "Active" User context (Who's documents are we seeing?)
    final String activeUserId = widget.targetUserId ?? widget.userData['uid'];
    final String activeUserName = widget.targetUserName ?? widget.userData['fullName'] ?? 'User';
    // If targetUserRole is provided, use it. Otherwise, use the current user's role (checking for Admin case)
    // If Admin is viewing a target, use target's role.
    final String activeUserRole = widget.targetUserRole ?? (role == 'Admin' ? 'Tenant' : role);

    // If Admin and NO target selected, show User Search List
    if (role == 'Admin' && widget.targetUserId == null) {
      return _buildAdminSearchScreen(theme);
    }

    // Otherwise, show Documents List (for logged in user OR selected user)
    return Scaffold(
        backgroundColor: Colors.white,
        appBar: widget.targetUserId != null 
          ? AppBar(
              title: Text("$activeUserName's Documents"),
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
              elevation: 0,
            )
          : null,
        body: SafeArea(
          child: Stack(
            children: [
              // --- Layer 1: The main content ---
              SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 180), // Increased padding to account for nav bar + FAB
                child: Column(
                  children: [
                    if (widget.targetUserId == null) // Only show header if not in sub-screen
                    ProfileHeader(
                      userName: activeUserName,
                      title: 'Your',
                      subtitleWidget: Row(
                        children: [
                          Text(
                            'Documents',
                            style: theme.textTheme.headlineLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: Colors.black,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text("📂", style: TextStyle(fontSize: 32)),
                        ],
                      ),
                      filterItems: const ['All', 'Contracts', 'IDs', 'Licenses', 'Receipts'],
                      selectedFilterIndex: _currentTabIndex,
                      onFilterSelected: (index) {
                        setState(() {
                          _currentTabIndex = index;
                        });
                      },
                      showNotification: true,
                    ),
                    
                    StreamBuilder<QuerySnapshot>(
                      // Use the effective role for the query so FirestoreService looks at the right field
                      stream: widget.firestoreService.getDocumentsForUser(activeUserId, activeUserRole),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Padding(
                            padding: EdgeInsets.only(top: 40.0),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        if (snapshot.hasError) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 40.0),
                            child: Center(child: Text("Error loading documents")),
                          );
                        }
                        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 40.0),
                            child: _buildEmptyState(),
                          );
                        }

                        final allDocs = snapshot.data!.docs;
                        
                        // Filter documents based on selected tab
                        final documents = _currentTabIndex == 0
                            ? allDocs // Show all
                            : allDocs.where((doc) {
                                final data = doc.data() as Map<String, dynamic>;
                                final category = (data['category'] as String?)?.toLowerCase() ?? '';
                                
                                switch (_currentTabIndex) {
                                  case 1: // Contracts
                                    return category.contains('contract') || category.contains('ejari');
                                  case 2: // IDs
                                    return category.contains('id') || category.contains('identification') || category.contains('passport');
                                  case 3: // Licenses
                                    return category.contains('license');
                                  case 4: // Receipts
                                    return category.contains('receipt') || category.contains('payment');
                                  default:
                                    return true;
                                }
                              }).toList();
                        
                        if (documents.isEmpty) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 40.0),
                            child: _buildEmptyState(),
                          );
                        }
                        
                        return ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(10.0, 0, 10.0, 20.0), 
                          itemCount: documents.length,
                          separatorBuilder: (context, index) => const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final doc = documents[index].data() as Map<String, dynamic>;
                            final uploadDate = doc['uploadDate']?.toDate();
                            return _buildDocumentTile(
                              context: context,
                              title: doc['name'] ?? 'Unnamed Document',
                              subtitle: uploadDate != null 
                                  ? 'Uploaded: ${DateFormat('MMM dd, yyyy').format(uploadDate)}'
                                  : 'Uploaded: Unknown',
                              icon: _getIconForFileName(doc['name'] ?? ''),
                              fileUrl: doc['fileUrl'],
                              category: doc['category'],
                            );
                          },
                        );
                      },
                    ),
                  ],
                ),
              ),

              // --- Layer 2: The Floating Button ---
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 90.0), // Increased padding to avoid nav bar
                  child: _buildUploadButton(),
                ),
              ),
            ],
          ),
        ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.only(bottom: 140.0), 
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.file_copy_outlined, size: 80, color: Colors.grey[300]),
          const SizedBox(height: 24),
          Text('No documents found', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(
            'Tap the "Upload" button to add a document.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
  
  Widget _buildDocumentTile({
    required BuildContext context,
    required String title,
    required String subtitle,
    required IconData icon,
    String? fileUrl,
    String? category,
  }) {
    final theme = Theme.of(context);
    
    // Extract file extension for display
    final fileExtension = title.split('.').last.toUpperCase();
    
    return GestureDetector(
      onTap: fileUrl != null ? () => _openDocument(fileUrl) : null,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: theme.colorScheme.secondaryContainer, // Uses theme color (grey/blue tint)
          borderRadius: BorderRadius.circular(32),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.onSurface,
                  fontSize: 14,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 12),
            
            // Inner Card (White + Colored Footer)
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(32),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // White Section
                  Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            // Left Column
                            Expanded(
                              flex: 1,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Document",
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: theme.colorScheme.onSurface,
                                      fontSize: 16,
                                    ),
                                  ),
                                  Text(
                                    "File",
                                    style: TextStyle(
                                      color: theme.colorScheme.onSurface.withOpacity(0.7),
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // Center Icon with Dashed Lines
                            Expanded(
                              flex: 1,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  CustomPaint(
                                    size: const Size(double.infinity, 1),
                                    painter: DashedLinePainter(color: Colors.grey.shade300),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: theme.colorScheme.primary,
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: theme.colorScheme.primary.withOpacity(0.3),
                                          blurRadius: 10,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: Icon(icon, color: Colors.white, size: 20),
                                  ),
                                ],
                              ),
                            ),
                            // Right Column
                            Expanded(
                              flex: 1,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    fileExtension,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: theme.colorScheme.onSurface,
                                    ),
                                  ),
                                  Text(
                                    "Type",
                                    style: TextStyle(
                                      color: theme.colorScheme.onSurface.withOpacity(0.7),
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        const Divider(height: 1, color: Color(0xFFEEEEEE)),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Uploaded",
                                    style: TextStyle(color: Colors.grey[500], fontSize: 10, fontWeight: FontWeight.w600),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    subtitle.replaceAll('Uploaded: ', ''),
                                    style: TextStyle(fontWeight: FontWeight.bold, color: theme.colorScheme.onSurface, fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  "Status",
                                  style: TextStyle(color: Colors.grey[500], fontSize: 10, fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  "Available",
                                  style: TextStyle(fontWeight: FontWeight.bold, color: theme.colorScheme.onSurface, fontSize: 11),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // Themed Footer
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary, // Matches system primary color (Blue/Green)
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(24),
                        bottomRight: Radius.circular(24),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildDocFooterStat("Category", category ?? _getCategoryName(title)),
                        Container(width: 1, height: 24, color: Colors.white.withOpacity(0.2)),
                        _buildDocFooterStat("Format", fileExtension),
                        Container(width: 1, height: 24, color: Colors.white.withOpacity(0.2)),
                        _buildDocFooterStat("Action", "Download"),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDocFooterStat(String label, String value) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withOpacity(0.8),
            fontSize: 9,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  String _getCategoryName(String fileName) {
    final lowerCaseName = fileName.toLowerCase();
    if (lowerCaseName.contains('contract') || lowerCaseName.contains('lease')) {
      return 'Contract';
    } else if (lowerCaseName.contains('id') || lowerCaseName.contains('passport')) {
      return 'ID';
    } else if (lowerCaseName.contains('receipt') || lowerCaseName.contains('payment')) {
      return 'Receipt';
    }
    return 'Other';
  }

  IconData _getIconForFileName(String fileName) {
    final lowerCaseName = fileName.toLowerCase();
    if (lowerCaseName.endsWith('.pdf')) return Icons.picture_as_pdf_rounded;
    if (lowerCaseName.endsWith('.doc') || lowerCaseName.endsWith('.docx')) return Icons.description_rounded;
    if (lowerCaseName.endsWith('.png') || lowerCaseName.endsWith('.jpg') || lowerCaseName.endsWith('.jpeg')) return Icons.image_rounded;
    return Icons.article_rounded;
  }
  
  Widget _buildUploadButton() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      child: ElevatedButton.icon(
        onPressed: _isUploading ? null : _pickAndUploadDocument,
        // Style is inherited from Theme
        icon: _isUploading
            ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
            : const Icon(Icons.upload_file_rounded),
        label: Text(
          _isUploading ? 'Uploading...' : 'Upload Document',
        ),
      ),
    );
  }

  // --- Admin Search View ---
  
  Widget _buildAdminSearchScreen(ThemeData theme) {
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            ProfileHeader(
              userName: widget.userData['fullName'] ?? 'Admin',
              title: 'Manage',
              subtitleWidget: Row(
                 children: [
                   Text(
                     'User Documents',
                     style: theme.textTheme.headlineLarge?.copyWith(
                       fontWeight: FontWeight.bold,
                       color: theme.colorScheme.onBackground,
                     ),
                   ),
                   const SizedBox(width: 8),
                   Icon(Icons.manage_search_rounded, size: 32, color: theme.colorScheme.primary),
                 ],
               ),
               showSearchBar: false, // We'll build our own custom search for this page
               showFilters: false,
            ),
            
            // Search Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: TextField(
                controller: _searchController,
                onChanged: _performSearch,
                decoration: InputDecoration(
                  hintText: 'Search users...',
                  prefixIcon: Icon(Icons.search, color: theme.colorScheme.onSurface.withOpacity(0.5)),
                  // Decoration inherited from Theme
                ),
              ),
            ),
            
            const SizedBox(height: 20),
            
            Expanded(
              child: _isSearching
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 10),
                    itemCount: _searchResults.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 20),
                    itemBuilder: (context, index) {
                      final user = _searchResults[index];
                      final role = user['role'] ?? 'User';
                      final isTenant = role.toString().toLowerCase() == 'tenant';
                      
                      return InkWell(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => DocumentsScreen(
                                userData: widget.userData,
                                firestoreService: widget.firestoreService,
                                targetUserId: user['uid'],
                                targetUserName: user['fullName'],
                                targetUserRole: user['role'],
                              ),
                            ),
                          );
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3F4F6), // Light grey background like tickets
                            borderRadius: BorderRadius.circular(32),
                          ),
                          child: Column(
                            children: [
                              // Title/Header Area
                              Padding(
                                padding: const EdgeInsets.all(20.0),
                                child: Text(
                                  role.toString().toUpperCase(),
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFF1A1D1E),
                                    letterSpacing: 1.5,
                                  ),
                                ),
                              ),
                              
                              // Inner White Card
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(32),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.05),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.all(24.0),
                                      child: Column(
                                        children: [
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              // Left: Name & Email
                                              Expanded(
                                                flex: 4,
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      "Name",
                                                      style: TextStyle(
                                                        color: Colors.grey[500],
                                                        fontSize: 10,
                                                        fontWeight: FontWeight.w600,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 4),
                                                    Text(
                                                      user['fullName'] ?? 'Unknown',
                                                      style: const TextStyle(
                                                        fontWeight: FontWeight.bold,
                                                        color: Color(0xFF1A1D1E),
                                                        fontSize: 16,
                                                      ),
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                    const SizedBox(height: 8),
                                                    Text(
                                                      user['email'] ?? 'No email',
                                                      style: TextStyle(
                                                        color: Colors.grey[600],
                                                        fontSize: 12,
                                                      ),
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              
                                              // Center: Dashed Line & Icon
                                              Expanded(
                                                flex: 3,
                                                child: Stack(
                                                  alignment: Alignment.center,
                                                  children: [
                                                    CustomPaint(
                                                      size: const Size(double.infinity, 1),
                                                      painter: DashedLinePainter(color: Colors.grey.shade300),
                                                    ),
                                                    Container(
                                                      padding: const EdgeInsets.all(12),
                                                      decoration: BoxDecoration(
                                                        color: theme.colorScheme.primary,
                                                        shape: BoxShape.circle,
                                                        boxShadow: [
                                                          BoxShadow(
                                                            color: theme.colorScheme.primary.withOpacity(0.3),
                                                            blurRadius: 10,
                                                            offset: const Offset(0, 4),
                                                          ),
                                                        ],
                                                      ),
                                                      child: Icon(
                                                        isTenant ? Icons.person : Icons.house_rounded,
                                                        color: Colors.white,
                                                        size: 20,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              
                                              // Right: Action
                                              Expanded(
                                                flex: 2,
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.end,
                                                  children: [
                                                    Text(
                                                      "Action",
                                                      style: TextStyle(
                                                        color: Colors.grey[500],
                                                        fontSize: 10,
                                                        fontWeight: FontWeight.w600,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 4),
                                                    Container(
                                                      padding: const EdgeInsets.all(8),
                                                      decoration: BoxDecoration(
                                                        color: const Color(0xFFF3F4F6),
                                                        borderRadius: BorderRadius.circular(12),
                                                      ),
                                                      child: const Icon(Icons.arrow_forward_rounded, size: 16),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    
                                    // Footer
                                    Container(
                                      padding: const EdgeInsets.symmetric(vertical: 16),
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme.primary,
                                        borderRadius: const BorderRadius.only(
                                          bottomLeft: Radius.circular(24),
                                          bottomRight: Radius.circular(24),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                        children: [
                                          _buildDocFooterStat("Role", role),
                                          Container(width: 1, height: 24, color: Colors.white.withOpacity(0.2)),
                                          _buildDocFooterStat("Status", "Active"), // Placeholder status
                                          Container(width: 1, height: 24, color: Colors.white.withOpacity(0.2)),
                                          _buildDocFooterStat("Docs", "View"),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
        ),
      ),
    );
  }
}

// Dashed Line Painter for document cards
class DashedLinePainter extends CustomPainter {
  final Color color;
  
  DashedLinePainter({required this.color});
  
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    
    const dashWidth = 5;
    const dashSpace = 3;
    double startX = 0;
    
    while (startX < size.width) {
      canvas.drawLine(
        Offset(startX, 0),
        Offset(startX + dashWidth, 0),
        paint,
      );
      startX += dashWidth + dashSpace;
    }
  }
  
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}