import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../app_state.dart';
import '../../data/supabase_service.dart';
import '../../routes.dart';
import 'referral_loan_application_screen.dart';
import 'add_product_dialog_updated.dart';
import 'loan_application_dialog.dart';

class MerchantProductsScreen extends StatefulWidget {
  const MerchantProductsScreen({Key? key}) : super(key: key);

  @override
  State<MerchantProductsScreen> createState() => _MerchantProductsScreenState();
}

class _MerchantProductsScreenState extends State<MerchantProductsScreen> {
  List<Map<String, dynamic>> products = [];
  String searchQuery = '';
  String selectedCategory = 'All';
  bool isLoading = true;
  final SupabaseService _supabaseService = SupabaseService();

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    setState(() {
      isLoading = true;
    });

    try {
      final currentUser = context.read<AppState>().currentUser;
      if (currentUser != null) {
        final merchantProducts = await _supabaseService.fetchMerchantProducts(currentUser.id);
        setState(() {
          products = merchantProducts;
          isLoading = false;
        });
      } else {
        setState(() {
          isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading products: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showAddProductDialog() {
    showDialog(
      context: context,
      builder: (context) => AddProductDialogUpdated(
        onProductAdded: (product) {
          setState(() {
            products.add(product);
          });
        },
      ),
    );
  }

  // Get tenure based on product category and price
  int _getTenureForProduct(Map<String, dynamic> product) {
    final category = product['category']?.toString().toLowerCase() ?? '';
    final price = product['price']?.toDouble() ?? 0.0;
    
    // Determine tenure based on category and price
    if (category.contains('ring') || category.contains('jewellery')) {
      if (price >= 100000) {
        return 24; // 24 months for expensive jewellery
      } else if (price >= 50000) {
        return 18; // 18 months for mid-range jewellery
      } else {
        return 12; // 12 months for affordable jewellery
      }
    } else if (category.contains('watch') || category.contains('timepiece')) {
      if (price >= 200000) {
        return 36; // 36 months for luxury watches
      } else if (price >= 100000) {
        return 24; // 24 months for premium watches
      } else {
        return 12; // 12 months for regular watches
      }
    } else if (category.contains('necklace') || category.contains('chain')) {
      if (price >= 150000) {
        return 30; // 30 months for expensive necklaces
      } else if (price >= 75000) {
        return 18; // 18 months for mid-range necklaces
      } else {
        return 12; // 12 months for affordable necklaces
      }
    } else if (category.contains('bracelet') || category.contains('bangle')) {
      if (price >= 80000) {
        return 20; // 20 months for expensive bracelets
      } else if (price >= 40000) {
        return 15; // 15 months for mid-range bracelets
      } else {
        return 12; // 12 months for affordable bracelets
      }
    } else if (category.contains('earring') || category.contains('stud')) {
      if (price >= 60000) {
        return 18; // 18 months for expensive earrings
      } else if (price >= 30000) {
        return 15; // 15 months for mid-range earrings
      } else {
        return 12; // 12 months for affordable earrings
      }
    } else {
      // Default tenure based on price for other categories
      if (price >= 200000) {
        return 36; // 36 months for very expensive items
      } else if (price >= 100000) {
        return 24; // 24 months for expensive items
      } else if (price >= 50000) {
        return 18; // 18 months for mid-range items
      } else {
        return 12; // 12 months for affordable items
      }
    }
  }


  void _showAddProductDialogOld() {
    // Controllers for all fields in your Supabase products table
    final nameController = TextEditingController();
    final descriptionController = TextEditingController();
    final categoryController = TextEditingController();
    final priceController = TextEditingController();
    final stockQuantityController = TextEditingController();
    final skuController = TextEditingController();
    final weightController = TextEditingController();
    final purityController = TextEditingController();
    final metalTypeController = TextEditingController();
    final gemstoneController = TextEditingController();
    final tagsController = TextEditingController();
    final discountPercentageController = TextEditingController(text: '0');
    final stockController = TextEditingController(); // For backward compatibility
    File? selectedImage;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF0C1620),
          title: const Text('Add New Product', style: TextStyle(color: const Color(0xFFFFFFFF))),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Image picker
                GestureDetector(
                  onTap: () async {
                    final ImagePicker picker = ImagePicker();
                    final XFile? image = await picker.pickImage(source: ImageSource.gallery);
                    if (image != null) {
                      setDialogState(() {
                        selectedImage = File(image.path);
                      });
                    }
                  },
                  child: Container(
                    height: 120,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: selectedImage != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(
                              selectedImage!,
                              fit: BoxFit.cover,
                            ),
                          )
                        : const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_photo_alternate, size: 40, color: Colors.grey),
                              Text('Tap to add image'),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameController,
                  decoration: InputDecoration(
                    labelText: 'Product Name',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descriptionController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'Description',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: categoryController,
                  decoration: InputDecoration(
                    labelText: 'Category',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: priceController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Price',
                    prefixText: '\$',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: stockController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Stock Quantity',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: skuController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'SKU (Stock Keeping Unit)',
                    hintText: 'e.g., JWL-001',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: weightController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Weight',
                    hintText: 'e.g., 2.5 grams',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameController.text.isNotEmpty &&
                    descriptionController.text.isNotEmpty &&
                    categoryController.text.isNotEmpty &&
                    priceController.text.isNotEmpty &&
                    stockController.text.isNotEmpty) {
                  
                  final currentUser = context.read<AppState>().currentUser;
                  if (currentUser == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('User not authenticated'),
                        backgroundColor: Colors.red,
                      ),
                    );
                    return;
                  }

                  try {
                    final uuid = const Uuid();
                    // Ensure merchant_id is a valid UUID
                    String merchantId = currentUser.id;
                    if (!_isValidUuid(merchantId)) {
                      merchantId = uuid.v4(); // Generate new UUID if current one is invalid
                    }
                    
                    // Validate input data
                    final price = double.tryParse(priceController.text);
                    final stock = int.tryParse(stockController.text);
                    
                    if (price == null || price <= 0) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Please enter a valid price'),
                          backgroundColor: Colors.red,
                        ),
                      );
                      return;
                    }
                    
                    if (stock == null || stock < 0) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Please enter a valid stock quantity'),
                          backgroundColor: Colors.red,
                        ),
                      );
                      return;
                    }
                    
                    // Use user ID directly as merchant ID to bypass RLS issues
                    debugPrint('Using user ID as merchant ID: ${currentUser.id}');

                    // Parse discount percentage
                    final discount = double.tryParse(discountPercentageController.text) ?? 0.0;
                    
                    // Parse tags string into array
                    List<String> tagsArray = [];
                    if (tagsController.text.trim().isNotEmpty) {
                      tagsArray = tagsController.text
                          .trim()
                          .split(',')
                          .map((tag) => tag.trim())
                          .where((tag) => tag.isNotEmpty)
                          .toList();
                    }
                    
                    // Upload image if selected
                    String? imageUrl;
                    if (selectedImage != null) {
                      try {
                        final supabaseService = SupabaseService();
                        final file = File(selectedImage!.path);
                        imageUrl = await supabaseService.uploadDocument(
                          file,
                          'product_${DateTime.now().millisecondsSinceEpoch}.jpg',
                          nameController.text,
                        );
                        debugPrint('Product image uploaded: $imageUrl');
                      } catch (e) {
                        debugPrint('Error uploading product image: $e');
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Error uploading image: $e'),
                            backgroundColor: Colors.orange,
                          ),
                        );
                      }
                    }

                    final productData = {
                      'id': uuid.v4(), // Generate UUID for the product
                      'merchant_id': merchantId, // Use user ID directly as merchant ID
                      'name': nameController.text.trim(),
                      'description': descriptionController.text.trim(),
                      'price': price,
                      'category': categoryController.text.trim(),
                      'image_url': imageUrl, // Use uploaded image URL
                      'weight': weightController.text.trim().isEmpty ? null : weightController.text.trim(),
                      'purity': purityController.text.trim().isEmpty ? null : purityController.text.trim(),
                      'is_active': true,
                      'created_at': DateTime.now().toIso8601String(),
                      'updated_at': DateTime.now().toIso8601String(),
                      'sku': skuController.text.trim().isEmpty ? null : skuController.text.trim(),
                      'stock_quantity': stock, // Use stock_quantity instead of stock
                      'discount_perc': discount, // Use form input
                      'tags': tagsArray.isEmpty ? null : tagsArray,
                      'metal_type': metalTypeController.text.trim().isEmpty ? null : metalTypeController.text.trim(),
                      'gemstone': gemstoneController.text.trim().isEmpty ? null : gemstoneController.text.trim(),
                      'stock': stock, // Keep both for compatibility
                    };

                    // Check if Supabase is configured
                    if (!_supabaseService.isConfigured) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Database not configured. Please check your connection.'),
                          backgroundColor: Colors.red,
                        ),
                      );
                      return;
                    }

                    debugPrint('=== ADDING PRODUCT TO SUPABASE ===');
                    debugPrint('Product data: $productData');
                    await _supabaseService.upsertProduct(productData);
                    debugPrint('✅ Product added to Supabase successfully!');
                    
                    Navigator.pop(context);
                    _loadProducts(); // Reload products from Supabase
                    
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Product added successfully to Supabase!'),
                        backgroundColor: Colors.green,
                      ),
                    );
                  } catch (e) {
                    String errorMessage = 'Error adding product: $e';
                    if (e.toString().contains('row-level security')) {
                      errorMessage = 'Permission denied. Please check your merchant account setup.';
                    } else if (e.toString().contains('42501')) {
                      errorMessage = 'Database permission error. Please contact support.';
                    }
                    
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(errorMessage),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: const Color(0xFFFFFFFF),
              ),
              child: const Text('Add Product'),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditProductDialog(Map<String, dynamic> product, int index) {
    final nameController = TextEditingController(text: product['name'] ?? '');
    final descriptionController = TextEditingController(text: product['description'] ?? '');
    final categoryController = TextEditingController(text: product['category'] ?? '');
    final priceController = TextEditingController(text: product['price']?.toString() ?? '');
    final stockController = TextEditingController(text: product['stock']?.toString() ?? '');
    final skuController = TextEditingController(text: product['sku'] ?? '');
    final weightController = TextEditingController(text: product['weight'] ?? '');
    final purityController = TextEditingController(text: product['purity'] ?? '');
    final metalTypeController = TextEditingController(text: product['metal_type'] ?? '');
    final gemstoneController = TextEditingController(text: product['gemstone'] ?? '');
    final tagsController = TextEditingController(text: _tagsToText(product['tags']));
    final discountPercentageController = TextEditingController(text: product['discount_perc']?.toString() ?? '0');
    File? selectedImage;
    if (product['imagePath'] != null) {
      selectedImage = File(product['imagePath']);
    }

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF0C1620),
          title: const Text('Edit Product', style: TextStyle(color: const Color(0xFFFFFFFF))),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Image picker
                GestureDetector(
                  onTap: () async {
                    final ImagePicker picker = ImagePicker();
                    final XFile? image = await picker.pickImage(source: ImageSource.gallery);
                    if (image != null) {
                      setDialogState(() {
                        selectedImage = File(image.path);
                      });
                    }
                  },
                  child: Container(
                    height: 120,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: selectedImage != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(
                              selectedImage!,
                              fit: BoxFit.cover,
                            ),
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              product['image_url'] != null
                                  ? ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Image.network(
                                        product['image_url'],
                                        fit: BoxFit.cover,
                                        width: 100,
                                        height: 100,
                                        errorBuilder: (context, error, stackTrace) {
                                          return _buildProductIcon(product);
                                        },
                                      ),
                                    )
                                  : _buildProductIcon(product),
                              const SizedBox(height: 8),
                              const Text('Tap to change image', style: TextStyle(color: Colors.grey)),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameController,
                  decoration: InputDecoration(
                    labelText: 'Product Name',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descriptionController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'Description',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: categoryController,
                  decoration: InputDecoration(
                    labelText: 'Category',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: priceController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Price',
                    prefixText: '\$',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: stockController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Stock Quantity',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: skuController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'SKU (Stock Keeping Unit)',
                    hintText: 'e.g., JWL-001',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: weightController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Weight',
                    hintText: 'e.g., 2.5 grams',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                try {
                  // Get current user from context
                  final currentUser = context.read<AppState>().currentUser;
                  if (currentUser == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('User not authenticated'),
                        backgroundColor: Colors.red,
                      ),
                    );
                    return;
                  }
                  
                  // Validate input data
                  final price = double.tryParse(priceController.text);
                  final stock = int.tryParse(stockController.text);
                  
                  if (price == null || price <= 0) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Please enter a valid price'),
                        backgroundColor: Colors.red,
                      ),
                    );
                    return;
                  }
                  
                  if (stock == null || stock < 0) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Please enter a valid stock quantity'),
                        backgroundColor: Colors.red,
                      ),
                    );
                    return;
                  }
                  
                  // Use user ID directly as merchant ID to bypass RLS issues
                  debugPrint('Using user ID as merchant ID for edit: ${currentUser.id}');
                  String merchantId = currentUser.id;
                  
                  // Parse discount percentage
                  final discount = double.tryParse(discountPercentageController.text) ?? 0.0;
                  
                  // Parse tags string into array
                  List<String> tagsArray = [];
                  if (tagsController.text.trim().isNotEmpty) {
                    tagsArray = tagsController.text
                        .trim()
                        .split(',')
                        .map((tag) => tag.trim())
                        .where((tag) => tag.isNotEmpty)
                        .toList();
                  }
                  
                  // Upload new image if selected
                  String? imageUrl = product['image_url'];
                  if (selectedImage != null) {
                    try {
                      final supabaseService = SupabaseService();
                      final file = File(selectedImage!.path);
                      imageUrl = await supabaseService.uploadDocument(
                        file,
                        'product_${DateTime.now().millisecondsSinceEpoch}.jpg',
                        nameController.text,
                      );
                      debugPrint('Updated product image uploaded: $imageUrl');
                    } catch (e) {
                      debugPrint('Error uploading new image: $e');
                    }
                  }

                  final productData = {
                    'id': product['id'], // Keep existing ID for updates
                    'merchant_id': merchantId,
                    'name': nameController.text.trim(),
                    'description': descriptionController.text.trim(),
                    'price': price,
                    'category': categoryController.text.trim(),
                    'image_url': imageUrl, // Keep existing or updated image URL
                    'weight': weightController.text.trim().isEmpty ? null : weightController.text.trim(),
                    'purity': purityController.text.trim().isEmpty ? null : purityController.text.trim(),
                    'is_active': true,
                    'updated_at': DateTime.now().toIso8601String(),
                    'sku': skuController.text.trim().isEmpty ? null : skuController.text.trim(),
                    'stock_quantity': stock, // Use stock_quantity
                    'discount_perc': discount, // Use form input
                    'tags': tagsArray.isEmpty ? null : tagsArray,
                    'metal_type': metalTypeController.text.trim().isEmpty ? null : metalTypeController.text.trim(),
                    'gemstone': gemstoneController.text.trim().isEmpty ? null : gemstoneController.text.trim(),
                    'stock': stock, // Keep both for compatibility
                  };

                  // Check if Supabase is configured
                  if (!_supabaseService.isConfigured) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Database not configured. Please check your connection.'),
                        backgroundColor: Colors.red,
                      ),
                    );
                    return;
                  }

                  await _supabaseService.updateProduct(productData);
                  Navigator.pop(context);
                  _loadProducts(); // Reload products from Supabase
                  
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Product updated successfully!'),
                      backgroundColor: Colors.green,
                    ),
                  );
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error updating product: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: const Color(0xFFFFFFFF),
              ),
              child: const Text('Update'),
            ),
          ],
        ),
      ),
    );
  }

  void _deleteProduct(int index) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF0C1620),
        title: const Text('Delete Product', style: TextStyle(color: const Color(0xFFFFFFFF))),
        content: Text('Are you sure you want to delete ${products[index]['name']}?', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                await _supabaseService.deleteProduct(products[index]['id']);
                Navigator.pop(context);
                _loadProducts(); // Reload products from Supabase
                
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Product deleted successfully!'),
                    backgroundColor: Colors.red,
                  ),
                );
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Error deleting product: $e'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: const Color(0xFFFFFFFF),
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  List<Map<String, dynamic>> get filteredProducts {
    return products.where((product) {
      final matchesSearch = product['name']
          .toString()
          .toLowerCase()
          .contains(searchQuery.toLowerCase());
      final matchesCategory = selectedCategory == 'All' || 
          product['category'] == selectedCategory;
      return matchesSearch && matchesCategory;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F1724),
      body: SafeArea(
        child: Column(
          children: [
            // Header with superadmin theme
            Container(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back, color: const Color(0xFFFFFFFF)),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Products Management',
                          style: TextStyle(
                            color: const Color(0xFFFFFFFF),
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Manage your merchant products',
                          style: TextStyle(
                            color: Color(0xFFFFFFFF).withOpacity(0.7),
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Search and Filter Section
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  // Search Bar
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF16202A),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: TextField(
                        onChanged: (value) {
                          setState(() {
                            searchQuery = value;
                          });
                        },
                        style: const TextStyle(color: const Color(0xFFFFFFFF)),
                        decoration: InputDecoration(
                          hintText: 'Search products...',
                          hintStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                          prefixIcon: Icon(Icons.search, color: Color(0xFFFFFFFF).withOpacity(0.7)),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Filter Button
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF16202A),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: IconButton(
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (context) => AlertDialog(
                            backgroundColor: const Color(0xFF0C1620),
                            title: const Text('Filter by Category', style: TextStyle(color: const Color(0xFFFFFFFF))),
                            content: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ListTile(
                                  title: const Text('All', style: TextStyle(color: const Color(0xFFFFFFFF))),
                                  leading: Radio<String>(
                                    value: 'All',
                                    groupValue: selectedCategory,
                                    onChanged: (value) {
                                      setState(() {
                                        selectedCategory = value!;
                                      });
                                      Navigator.pop(context);
                                    },
                                  ),
                                ),
                                ListTile(
                                  title: const Text('Jewellery', style: TextStyle(color: const Color(0xFFFFFFFF))),
                                  leading: Radio<String>(
                                    value: 'Jewellery',
                                    groupValue: selectedCategory,
                                    onChanged: (value) {
                                      setState(() {
                                        selectedCategory = value!;
                                      });
                                      Navigator.pop(context);
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                      icon: Icon(Icons.filter_list, color: Color(0xFFFFFFFF).withOpacity(0.7)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Products Grid
            Expanded(
              child: isLoading
                  ? const Center(
                      child: CircularProgressIndicator(),
                    )
                  : filteredProducts.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.inventory_2_outlined,
                                size: 80,
                                color: Color(0xFFFFFFFF).withOpacity(0.54),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'No products found',
                                style: TextStyle(
                                  fontSize: 18,
                                  color: Color(0xFFFFFFFF).withOpacity(0.7),
                                ),
                              ),
                            ],
                          ),
                        )
                      : GridView.builder(
                          padding: const EdgeInsets.all(16),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            childAspectRatio: 0.8, // Optimized for mobile screens
                            crossAxisSpacing: 12, // Reduced spacing for mobile
                            mainAxisSpacing: 12, // Reduced spacing for mobile
                          ),
                          itemCount: filteredProducts.length,
                          itemBuilder: (context, index) {
                            final product = filteredProducts[index];
                            final actualIndex = products.indexOf(product);
                            
                            return Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFF12202B),
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.3),
                                    spreadRadius: 1,
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Product Image - Optimized for mobile
                                  Container(
                                    height: 100, // Reduced height for mobile
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF16202A),
                                      borderRadius: const BorderRadius.only(
                                        topLeft: Radius.circular(12),
                                        topRight: Radius.circular(12),
                                      ),
                                    ),
                                    child: product['image_url'] != null
                                        ? ClipRRect(
                                            borderRadius: const BorderRadius.only(
                                              topLeft: Radius.circular(12),
                                              topRight: Radius.circular(12),
                                            ),
                                            child: Image.network(
                                              product['image_url'],
                                              fit: BoxFit.cover,
                                              width: double.infinity,
                                              errorBuilder: (context, error, stackTrace) {
                                                return _buildProductIcon(product);
                                              },
                                            ),
                                          )
                                        : _buildProductIcon(product),
                                  ),
                                  
                                  // Content area with flexible layout
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.all(6), // Further reduced padding
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          // Product Name - Most important, always visible
                                          Flexible(
                                            child: Text(
                                              product['name'],
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                                color: const Color(0xFFFFFFFF),
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          
                                          // Category and Price in one row to save space
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  product['category'],
                                                  style: TextStyle(
                                                    fontSize: 8,
                                                    color: Color(0xFFFFFFFF).withOpacity(0.7),
                                                  ),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              Text(
                                                '\$${product['price'].toStringAsFixed(2)}',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.cyanAccent,
                                                ),
                                              ),
                                            ],
                                          ),
                                          
                                          // Stock - Compact single line
                                          Row(
                                            children: [
                                              Icon(
                                                Icons.inventory_2,
                                                size: 8,
                                                color: product['stock'] > 10
                                                    ? Colors.cyanAccent
                                                    : Colors.orange,
                                              ),
                                              const SizedBox(width: 2),
                                              Text(
                                                '${product['stock']}',
                                                style: TextStyle(
                                                  fontSize: 9, // Further reduced font size
                                                  color: product['stock'] > 10
                                                      ? Colors.cyanAccent
                                                      : Colors.orange,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ],
                                          ),
                                          
                                          // Action Buttons - Compact layout
                                          Row(
                                            children: [
                                              Expanded(
                                                child: ElevatedButton(
                                                  onPressed: () {
                                                    final calculatedTenure = _getTenureForProduct(product);
                                                    final loanAmount = product['price']?.toDouble() ?? 0.0;
                                                    // Show loan application coming soon message
                                                    ScaffoldMessenger.of(context).showSnackBar(
                                                      SnackBar(
                                                        content: Text('Loan application for ${product['name']} coming soon!'),
                                                        backgroundColor: Colors.orange,
                                                        duration: const Duration(seconds: 3),
                                                      ),
                                                    );
                                                  },
                                                  style: ElevatedButton.styleFrom(
                                                    backgroundColor: Colors.green,
                                                    foregroundColor: const Color(0xFFFFFFFF),
                                                    padding: const EdgeInsets.symmetric(vertical: 2),
                                                    elevation: 0,
                                                    minimumSize: const Size(0, 24),
                                                  ),
                                                  child: const Icon(Icons.account_balance, size: 10),
                                                ),
                                              ),
                                              const SizedBox(width: 1),
                                              Expanded(
                                                child: ElevatedButton(
                                                  onPressed: () => _showEditProductDialog(product, actualIndex),
                                                  style: ElevatedButton.styleFrom(
                                                    backgroundColor: Colors.cyanAccent,
                                                    foregroundColor: Colors.black,
                                                    padding: const EdgeInsets.symmetric(vertical: 2),
                                                    elevation: 0,
                                                    minimumSize: const Size(0, 24),
                                                  ),
                                                  child: const Icon(Icons.edit, size: 10),
                                                ),
                                              ),
                                              const SizedBox(width: 1),
                                              Expanded(
                                                child: ElevatedButton(
                                                  onPressed: () => _deleteProduct(actualIndex),
                                                  style: ElevatedButton.styleFrom(
                                                    backgroundColor: Colors.red,
                                                    foregroundColor: const Color(0xFFFFFFFF),
                                                    padding: const EdgeInsets.symmetric(vertical: 2),
                                                    elevation: 0,
                                                    minimumSize: const Size(0, 24),
                                                  ),
                                                  child: const Icon(Icons.delete, size: 10),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Refer Loan Button
          Container(
            width: double.infinity,
            margin: const EdgeInsets.symmetric(horizontal: 20),
            child: ElevatedButton.icon(
              onPressed: () => Navigator.pushNamed(
                context,
                Routes.referralLoanApplication,
                arguments: {
                  'loanAmount': 0.0,
                  'tenureMonths': 12,
                },
              ),
              icon: const Icon(Icons.account_balance),
              label: const Text('Refer a New Loan'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: const Color(0xFFFFFFFF),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Add Product Button
          Container(
            width: double.infinity,
            margin: const EdgeInsets.symmetric(horizontal: 20),
            child: ElevatedButton.icon(
              onPressed: () => _showAddProductDialog(),
              icon: const Icon(Icons.add),
              label: const Text('Add New Product'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.cyanAccent,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Helper method to validate UUID format
  bool _isValidUuid(String uuid) {
    final uuidRegex = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$', caseSensitive: false);
    return uuidRegex.hasMatch(uuid);
  }

  String _tagsToText(dynamic tags) {
    if (tags == null) return '';
    if (tags is List) {
      return tags.map((e) => e?.toString() ?? '').where((e) => e.isNotEmpty).join(', ');
    }
    return tags.toString();
  }

  Widget _buildProductIcon(Map<String, dynamic> product) {
    final category = (product['category'] ?? '').toLowerCase();
    IconData iconData;
    Color iconColor;
    
    // Choose icon and color based on category
    if (category.contains('jewellery') || category.contains('ring') || category.contains('necklace')) {
      iconData = Icons.diamond;
      iconColor = Colors.amber;
    } else if (category.contains('watch') || category.contains('clock')) {
      iconData = Icons.watch;
      iconColor = Colors.blue;
    } else if (category.contains('bike') || category.contains('vehicle')) {
      iconData = Icons.motorcycle;
      iconColor = Colors.orange;
    } else if (category.contains('phone') || category.contains('mobile')) {
      iconData = Icons.phone_android;
      iconColor = const Color(0xFFD4AF37);
    } else if (category.contains('laptop') || category.contains('computer')) {
      iconData = Icons.laptop;
      iconColor = Colors.green;
    } else {
      iconData = Icons.inventory_2;
      iconColor = Colors.grey[400]!;
    }
    
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            iconColor.withOpacity(0.1),
            iconColor.withOpacity(0.05),
          ],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              iconData,
              size: 60,
              color: iconColor,
            ),
            const SizedBox(height: 8),
            Text(
              product['name'] ?? 'Product',
              style: TextStyle(
                color: iconColor,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

