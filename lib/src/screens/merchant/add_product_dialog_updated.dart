import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:uuid/uuid.dart';
import '../../data/supabase_service.dart';
import '../../app_state.dart';
import 'package:provider/provider.dart';

class AddProductDialogUpdated extends StatefulWidget {
  final Function(Map<String, dynamic>) onProductAdded;

  const AddProductDialogUpdated({
    super.key,
    required this.onProductAdded,
  });

  @override
  State<AddProductDialogUpdated> createState() => _AddProductDialogUpdatedState();
}

class _AddProductDialogUpdatedState extends State<AddProductDialogUpdated> {
  final _formKey = GlobalKey<FormState>();
  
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
  
  File? selectedImage;
  bool isActive = true;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add New Product', style: TextStyle(color: const Color(0xFFFFFFFF))),
      backgroundColor: const Color(0xFF12202B),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Image picker
              GestureDetector(
                onTap: () async {
                  final ImagePicker picker = ImagePicker();
                  final XFile? image = await picker.pickImage(source: ImageSource.gallery);
                  if (image != null) {
                    setState(() {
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
                            Text('Tap to add image', style: TextStyle(color: Colors.grey)),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 16),
              
              // Product Name (Required)
              TextFormField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: 'Product Name *',
                  hintText: 'Enter product name',
                  border: OutlineInputBorder(),
                  labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  hintStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.54)),
                  filled: true,
                  fillColor: Color(0xFFFFFFFF).withOpacity(0.1),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF), fontSize: 16),
                validator: (value) => value?.isEmpty == true ? 'Product name is required' : null,
              ),
              const SizedBox(height: 12),
              
              // Description (Required)
              TextFormField(
                controller: descriptionController,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Description *',
                  hintText: 'Enter product description',
                  border: OutlineInputBorder(),
                  labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  hintStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.54)),
                  filled: true,
                  fillColor: Color(0xFFFFFFFF).withOpacity(0.1),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF), fontSize: 16),
                validator: (value) => value?.isEmpty == true ? 'Description is required' : null,
              ),
              const SizedBox(height: 12),
              
              // Category
              TextFormField(
                controller: categoryController,
                decoration: InputDecoration(
                  labelText: 'Category',
                  hintText: 'e.g., Jewellery, Watch, Ring',
                  border: OutlineInputBorder(),
                  labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  hintStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.54)),
                  filled: true,
                  fillColor: Color(0xFFFFFFFF).withOpacity(0.1),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF), fontSize: 16),
              ),
              const SizedBox(height: 12),
              
              // Price (Required)
              TextFormField(
                controller: priceController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Price *',
                  hintText: 'Enter price',
                  prefixText: '\$',
                  border: OutlineInputBorder(),
                  labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  hintStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.54)),
                  filled: true,
                  fillColor: Color(0xFFFFFFFF).withOpacity(0.1),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF), fontSize: 16),
                validator: (value) {
                  if (value?.isEmpty == true) return 'Price is required';
                  if (double.tryParse(value!) == null) return 'Enter a valid price';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              
              // Stock Quantity
              TextFormField(
                controller: stockQuantityController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Stock Quantity',
                  hintText: 'Enter stock quantity',
                  border: OutlineInputBorder(),
                  labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  hintStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.54)),
                  filled: true,
                  fillColor: Color(0xFFFFFFFF).withOpacity(0.1),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF), fontSize: 16),
              ),
              const SizedBox(height: 12),
              
              // SKU
              TextFormField(
                controller: skuController,
                decoration: InputDecoration(
                  labelText: 'SKU (Stock Keeping Unit)',
                  hintText: 'e.g., JWL-001',
                  border: OutlineInputBorder(),
                  labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  hintStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.54)),
                  filled: true,
                  fillColor: Color(0xFFFFFFFF).withOpacity(0.1),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF), fontSize: 16),
              ),
              const SizedBox(height: 12),
              
              // Weight
              TextFormField(
                controller: weightController,
                decoration: InputDecoration(
                  labelText: 'Weight',
                  hintText: 'e.g., 2.5 grams',
                  border: OutlineInputBorder(),
                  labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  hintStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.54)),
                  filled: true,
                  fillColor: Color(0xFFFFFFFF).withOpacity(0.1),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF), fontSize: 16),
              ),
              const SizedBox(height: 12),
              
              // Purity
              TextFormField(
                controller: purityController,
                decoration: InputDecoration(
                  labelText: 'Purity',
                  hintText: 'e.g., 18K, 24K, 925 Silver',
                  border: OutlineInputBorder(),
                  labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  hintStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.54)),
                  filled: true,
                  fillColor: Color(0xFFFFFFFF).withOpacity(0.1),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF), fontSize: 16),
              ),
              const SizedBox(height: 12),
              
              // Metal Type
              TextFormField(
                controller: metalTypeController,
                decoration: InputDecoration(
                  labelText: 'Metal Type',
                  hintText: 'e.g., Gold, Silver, Diamond',
                  border: OutlineInputBorder(),
                  labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  hintStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.54)),
                  filled: true,
                  fillColor: Color(0xFFFFFFFF).withOpacity(0.1),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF), fontSize: 16),
              ),
              const SizedBox(height: 12),
              
              // Gemstone
              TextFormField(
                controller: gemstoneController,
                decoration: InputDecoration(
                  labelText: 'Gemstone',
                  hintText: 'e.g., Diamond, Ruby, Emerald',
                  border: OutlineInputBorder(),
                  labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  hintStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.54)),
                  filled: true,
                  fillColor: Color(0xFFFFFFFF).withOpacity(0.1),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF), fontSize: 16),
              ),
              const SizedBox(height: 12),
              
              // Tags
              TextFormField(
                controller: tagsController,
                decoration: InputDecoration(
                  labelText: 'Tags',
                  hintText: 'e.g., ring, necklace, bracelet (comma separated)',
                  border: OutlineInputBorder(),
                  labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  hintStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.54)),
                  filled: true,
                  fillColor: Color(0xFFFFFFFF).withOpacity(0.1),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF), fontSize: 16),
              ),
              const SizedBox(height: 12),
              
              // Discount Percentage
              TextFormField(
                controller: discountPercentageController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Discount Percentage',
                  hintText: 'e.g., 10 for 10%',
                  suffixText: '%',
                  border: OutlineInputBorder(),
                  labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  hintStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.54)),
                  filled: true,
                  fillColor: Color(0xFFFFFFFF).withOpacity(0.1),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF), fontSize: 16),
              ),
              const SizedBox(height: 12),
              
              // Active Status
              Row(
                children: [
                  Checkbox(
                    value: isActive,
                    onChanged: (value) => setState(() => isActive = value ?? true),
                    activeColor: Colors.cyanAccent,
                  ),
                  Text('Product is active', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
        ),
        ElevatedButton(
          onPressed: _addProduct,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.cyanAccent,
            foregroundColor: Colors.black,
          ),
          child: const Text('Add Product'),
        ),
      ],
    );
  }

  Future<void> _addProduct() async {
    if (_formKey.currentState?.validate() == true) {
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
        final merchantId = currentUser.id;
        
        // Parse input data
        final price = double.tryParse(priceController.text);
        final stockQuantity = int.tryParse(stockQuantityController.text) ?? 0;
        final discountPercentage = double.tryParse(discountPercentageController.text) ?? 0.0;
        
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
        
        if (price == null || price <= 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Please enter a valid price'),
              backgroundColor: Colors.red,
            ),
          );
          return;
        }

        // Upload image if selected
        String? imageUrl;
        if (selectedImage != null) {
          final supabaseService = SupabaseService();
          final file = File(selectedImage!.path);
          imageUrl = await supabaseService.uploadDocument(
            file,
            'product_${DateTime.now().millisecondsSinceEpoch}.jpg',
            nameController.text,
          );
        }

        // Create product data matching your Supabase schema exactly
        final productData = {
          'id': uuid.v4(), // Generate UUID for the product
          'merchant_id': merchantId,
          'name': nameController.text.trim(),
          'description': descriptionController.text.trim(),
          'price': price,
          'category': categoryController.text.trim().isEmpty ? null : categoryController.text.trim(),
          'image_url': imageUrl,
          'weight': weightController.text.trim().isEmpty ? null : weightController.text.trim(),
          'purity': purityController.text.trim().isEmpty ? null : purityController.text.trim(),
          'is_active': isActive,
          'created_at': DateTime.now().toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
          'sku': skuController.text.trim().isEmpty ? null : skuController.text.trim(),
          'stock_quantity': stockQuantity,
          'discount_percentage': discountPercentage,
          'tags': tagsArray.isEmpty ? null : tagsArray,
          'metal_type': metalTypeController.text.trim().isEmpty ? null : metalTypeController.text.trim(),
          'gemstone': gemstoneController.text.trim().isEmpty ? null : gemstoneController.text.trim(),
          // Add stock for backward compatibility
          'stock': stockQuantity,
        };

        // Add product to Supabase
        final supabaseService = SupabaseService();
        await supabaseService.addProduct(productData);

        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Product added successfully!'),
            backgroundColor: Colors.green,
          ),
        );

        // Call the callback with the new product
        widget.onProductAdded(productData);

        // Close dialog
        Navigator.pop(context);

      } catch (e) {
        print('Error adding product: $e');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error adding product: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}
