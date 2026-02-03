// Test script to verify product insertion
// Run this to test if products are being stored correctly

import 'package:flutter/material.dart';
import 'lib/src/data/supabase_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  final supabaseService = SupabaseService();
  
  print('Testing product insertion...');
  
  // Test product data
  final testProduct = {
    'id': 'test-product-${DateTime.now().millisecondsSinceEpoch}',
    'name': 'Test Gold Ring',
    'description': 'Test Description',
    'category': 'Gold',
    'price': 50000.0,
    'stock': 5,
    'merchant_id': 'test-merchant-id',
    'is_active': true,
    'image_url': null,
    'created_at': DateTime.now().toIso8601String(),
    'updated_at': DateTime.now().toIso8601String(),
  };
  
  try {
    print('Attempting to insert test product...');
    await supabaseService.upsertProduct(testProduct);
    print('✅ Product inserted successfully!');
    
    // Wait a moment
    await Future.delayed(Duration(seconds: 2));
    
    // Check if product exists
    print('Checking if product exists...');
    await supabaseService.debugCheckAllProducts();
    
    // Try to fetch active products
    print('Fetching active products...');
    final products = await supabaseService.fetchActiveProducts();
    print('Found ${products.length} active products');
    
    for (var product in products) {
      print('Product: ${product['name']} - Active: ${product['is_active']}');
    }
    
  } catch (e) {
    print('❌ Error: $e');
  }
}




























