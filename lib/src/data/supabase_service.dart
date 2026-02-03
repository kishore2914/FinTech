import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../services/notification_service.dart';
import '../services/push_notification_service.dart';
import '../services/notification_popup_service.dart';

class SupabaseService {
  static final SupabaseService _instance = SupabaseService._();
  SupabaseService._();
  factory SupabaseService() => _instance;

  SupabaseClient? get _client {
    try {
      // Even without an auth session, anon access works if RLS permits
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  bool get isConfigured {
    try {
      // If initialize wasn't called, this throws
      Supabase.instance.client;
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> fetchActiveProducts() async {
    final c = _client;
    debugPrint('=== FETCHING ALL PRODUCTS FROM NEW SCHEMA ===');
    if (c == null) {
      debugPrint('❌ Supabase client is null, returning empty list');
      return [];
    }
    
    try {
      debugPrint('📊 Querying products table (new schema)...');
      // Fetch ALL products from new schema (not just active ones)
      // Migration is complete, so all products in table are from new schema
      final res = await c
          .from('products')
          .select('*')
          .order('created_at', ascending: false);
      
      final allProducts = (res as List).cast<Map<String, dynamic>>();
      debugPrint('📊 Raw query returned ${allProducts.length} total products');
      
      // Since migration is complete, all products should be from new schema
      // Only filter out if we detect old schema indicators (safety check)
      final newSchemaProducts = allProducts.where((product) {
        final merchantId = product['merchant_id'];
        final merchantIdStr = merchantId?.toString() ?? '';
        
        // Check if merchant_id is UUID format (required for new schema)
        final isUuidFormat = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', caseSensitive: false)
            .hasMatch(merchantIdStr);
        
        // Safety check: reject products with non-UUID merchant_id (old schema remnants)
        if (!isUuidFormat && merchantIdStr.isNotEmpty) {
          debugPrint('⚠️ FILTERED OUT (non-UUID merchant_id): ${product['name'] ?? 'Unknown'} - merchant_id: $merchantIdStr');
          return false;
        }
        
        return true; // Accept all products with UUID merchant_id
      }).toList();
      
      debugPrint('✅ Loaded ${newSchemaProducts.length} products from NEW schema');
      
      // Log product details for debugging
      if (newSchemaProducts.isEmpty) {
        debugPrint('⚠️ No products found in database');
        debugPrint('💡 Run ADD_TEST_PRODUCTS.sql in Supabase to add test products');
      } else {
        debugPrint('📦 Products found:');
        for (var product in newSchemaProducts) {
          debugPrint('   - ${product['name'] ?? 'Unnamed'} (ID: ${product['id']})');
          debugPrint('     Price: ${product['price']} | Active: ${product['is_active']}');
          if (product['merchant_id'] != null) debugPrint('     Merchant ID: ${product['merchant_id']}');
          if (product['interest_rate'] != null) debugPrint('     Interest Rate: ${product['interest_rate']}%');
          if (product['metal_type'] != null) debugPrint('     Metal: ${product['metal_type']}');
          if (product['purity'] != null) debugPrint('     Purity: ${product['purity']}');
          // Log discount percentage
          final discountPerc = product['discount_perc'] ?? product['discount_percentage'] ?? product['discount_percent'] ?? 'null';
          debugPrint('     Discount %: $discountPerc (type: ${discountPerc.runtimeType})');
        }
      }
      
      return newSchemaProducts;
    } catch (e) {
      debugPrint('❌ Error fetching products from new schema: $e');
      debugPrint('Error type: ${e.runtimeType}');
      debugPrint('Error stack: ${StackTrace.current}');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> fetchMerchantProducts(String merchantId) async {
    final c = _client;
    if (c == null) {
      debugPrint('Supabase client is null, returning empty list');
      return [];
    }
    
    try {
      debugPrint('=== FETCHING MERCHANT PRODUCTS (NEW SCHEMA) ===');
      debugPrint('Merchant ID: $merchantId');
      
      // Fetch products for this specific merchant from new schema
      // Note: merchant_id is now UUID in new schema, so ensure merchantId is UUID format
      final res = await c
          .from('products')
          .select('*')
          .eq('merchant_id', merchantId)
          .eq('is_active', true)
          .order('created_at', ascending: false);
      
      final products = (res as List).cast<Map<String, dynamic>>();
      debugPrint('✅ Found ${products.length} active products for merchant $merchantId from new schema');
      
      // Debug: Log each product
      for (var product in products) {
        debugPrint('📦 Merchant Product: ${product['name']} - Price: ${product['price']} - Stock: ${product['stock_qty']}');
        if (product['interest_rate'] != null) debugPrint('   Interest Rate: ${product['interest_rate']}%');
      }
      
      return products;
    } catch (e) {
      debugPrint('❌ Error fetching merchant products from new schema: $e');
      debugPrint('Error stack: ${StackTrace.current}');
      return [];
    }
  }

  // Cache for metal pricing to avoid repeated fetches
  Map<String, Map<String, double>>? _metalPricingCache;
  DateTime? _metalPricingCacheTime;
  static const Duration _cacheValidity = Duration(minutes: 5); // Cache for 5 minutes to get recent updates

  /// Fetch metal pricing rates from Supabase
  /// Returns a map of metal_type -> purity -> price_per_gram
  /// Handles purity formats like "14K (58.5%)" by extracting "14K" or "14k"
  Future<Map<String, Map<String, double>>> fetchMetalPricing({bool forceRefresh = false}) async {
    final c = _client;
    
    // Return cached data if available and not expired
    if (!forceRefresh && 
        _metalPricingCache != null && 
        _metalPricingCacheTime != null &&
        DateTime.now().difference(_metalPricingCacheTime!) < _cacheValidity) {
      debugPrint('📊 Using cached metal pricing data');
      return _metalPricingCache!;
    }
    
    if (c == null) {
      debugPrint('❌ Supabase client is null, returning empty map');
      return _metalPricingCache ?? {};
    }
    
    try {
      debugPrint('=== FETCHING METAL PRICING FROM SUPABASE ===');
      
      // Fetch all metal pricing records, ordered by most recently updated first
      // This ensures we get the latest rates
      debugPrint('📊 Attempting to fetch from metal_pricing table...');
      
      // Try the query - if it fails due to RLS, we'll catch it
      dynamic res;
      try {
        // Order by updated_at DESC to get most recently updated rates first
        // The code below will deduplicate by keeping only the first (most recent) record
        // for each metal_type + purity combination
        res = await c
            .from('metal_pricing')
            .select('metal_type, purity, price_per_gram, updated_at, created_at')
            .order('updated_at', ascending: false)
            .order('metal_type')
            .order('purity');
      } catch (queryError) {
        debugPrint('❌ Query error (trying without updated_at): $queryError');
        // Try without updated_at column in case it doesn't exist
        try {
          res = await c
              .from('metal_pricing')
              .select('metal_type, purity, price_per_gram')
              .order('metal_type')
              .order('purity');
        } catch (e2) {
          debugPrint('❌ Second query attempt also failed, trying basic select: $e2');
          // Last resort: try basic select
          try {
            res = await c
                .from('metal_pricing')
                .select('*');
          } catch (e3) {
            debugPrint('❌ All query attempts failed: $e3');
            rethrow;
          }
        }
      }
      
      debugPrint('📊 Raw response type: ${res.runtimeType}');
      debugPrint('📊 Raw response length: ${res is List ? (res as List).length : 'N/A'}');
      
      final pricingList = (res as List).cast<Map<String, dynamic>>();
      debugPrint('✅ Fetched ${pricingList.length} metal pricing records');
      
      if (pricingList.isEmpty) {
        debugPrint('⚠️ WARNING: No records returned from metal_pricing table!');
        debugPrint('   Check if:');
        debugPrint('   1. Table name is correct: metal_pricing');
        debugPrint('   2. Table has data');
        debugPrint('   3. RLS policies allow SELECT access');
        return {};
      }
      
      // Organize data by metal_type -> purity -> price_per_gram
      final Map<String, Map<String, double>> pricingMap = {};
      
      for (var pricing in pricingList) {
        debugPrint('📦 Processing record: $pricing');
        
        final metalType = (pricing['metal_type'] ?? 'Gold').toString().trim();
        final metalTypeLower = metalType.toLowerCase();
        final purityRaw = (pricing['purity'] ?? '').toString();
        final pricePerGram = pricing['price_per_gram'];
        final updatedAt = pricing['updated_at'];
        
        debugPrint('   metal_type: "$metalType" → "$metalTypeLower"');
        debugPrint('   purity: "$purityRaw"');
        debugPrint('   price_per_gram: $pricePerGram (type: ${pricePerGram.runtimeType})');
        if (updatedAt != null) {
          debugPrint('   updated_at: $updatedAt');
        }
        
        if (pricePerGram == null) {
          debugPrint('   ⚠️ Skipping: price_per_gram is null');
          continue;
        }
        
        final priceValue = (pricePerGram is num) ? pricePerGram.toDouble() : (double.tryParse(pricePerGram.toString()) ?? 0.0);
        debugPrint('   Parsed price: $priceValue');
        
        if (priceValue <= 0) {
          debugPrint('   ⚠️ Skipping: price is 0 or negative');
          continue;
        }
        
        // Extract purity key from formats like "14K (58.5%)", "24K (99.9%)", "850 (Jewelry)"
        String purityKey = _extractPurityKey(purityRaw);
        debugPrint('   Extracted purity key: "$purityKey"');
        
        if (!pricingMap.containsKey(metalTypeLower)) {
          pricingMap[metalTypeLower] = {};
        }
        
        // If we already have this metal_type + purity combination, keep the most recent one
        // Since we ordered by updated_at DESC, the first occurrence is the most recent
        if (!pricingMap[metalTypeLower]!.containsKey(purityKey)) {
          // Store with normalized purity key (e.g., "14k")
          pricingMap[metalTypeLower]![purityKey] = priceValue;
          
          // Also store with original format for flexibility
          final purityLower = purityRaw.toLowerCase().trim();
          if (purityLower != purityKey) {
            pricingMap[metalTypeLower]![purityLower] = priceValue;
          }
          
          debugPrint('   ✅ Stored: $metalTypeLower[$purityKey] = ₹$priceValue/gram');
        } else {
          debugPrint('   ℹ️ Skipping duplicate: $metalTypeLower[$purityKey] (keeping first/most recent)');
        }
      }
      
      // Update cache
      _metalPricingCache = pricingMap;
      _metalPricingCacheTime = DateTime.now();
      
      debugPrint('✅ Metal pricing loaded: ${pricingMap.length} metal types');
      if (pricingMap.isNotEmpty) {
        pricingMap.forEach((metal, purities) {
          debugPrint('   $metal: ${purities.length} purities');
        });
      } else {
        debugPrint('❌ ERROR: pricingMap is empty after processing!');
      }
      return pricingMap;
    } catch (e) {
      debugPrint('❌ Error fetching metal pricing: $e');
      debugPrint('Error stack: ${StackTrace.current}');
      
      // Check for specific error types
      if (e.toString().contains('does not exist') || e.toString().contains('PGRST')) {
        debugPrint('⚠️ metal_pricing table not found. Please ensure the table exists in Supabase');
      } else if (e.toString().contains('permission') || e.toString().contains('RLS') || e.toString().contains('row-level security')) {
        debugPrint('⚠️ RLS (Row Level Security) is blocking access to metal_pricing table');
        debugPrint('   Please run FIX_METAL_PRICING_RLS.sql in Supabase SQL Editor');
      } else if (e.toString().contains('PGRST116')) {
        debugPrint('⚠️ No rows returned - check RLS policies or table has no data');
      }
      
      return _metalPricingCache ?? {};
    }
  }

  /// Extract purity key from various formats
  /// Examples:
  ///   "14K (58.5%)" → "14k"
  ///   "24K (99.9%)" → "24k"
  ///   "850 (Jewelry)" → "850"
  ///   "925 (Sterling)" → "925"
  ///   "14K" → "14k"
  String _extractPurityKey(String purity) {
    final purityTrimmed = purity.trim();
    
    // Try to extract karat format (e.g., "14K", "24K")
    final karatMatch = RegExp(r'(\d+)\s*k', caseSensitive: false).firstMatch(purityTrimmed);
    if (karatMatch != null) {
      return '${karatMatch.group(1)}k';
    }
    
    // Try to extract numeric purity (e.g., "850", "925", "900")
    final numericMatch = RegExp(r'^(\d+)').firstMatch(purityTrimmed);
    if (numericMatch != null) {
      return numericMatch.group(1)!;
    }
    
    // Return lowercase version of original
    return purityTrimmed.toLowerCase();
  }

  /// Get price per gram for a specific metal type and purity
  /// Returns null if not found
  Future<double?> getMetalRatePerGram(String metalType, String purity) async {
    final pricing = await fetchMetalPricing();
    final metalTypeLower = metalType.toLowerCase();
    final purityLower = purity.toLowerCase().trim();
    
    // Check if metal type exists
    if (!pricing.containsKey(metalTypeLower)) {
      debugPrint('⚠️ Metal type "$metalType" not found in metal_pricing table');
      return null;
    }
    
    // Try direct match first
    if (pricing[metalTypeLower]!.containsKey(purityLower)) {
      return pricing[metalTypeLower]![purityLower];
    }
    
    // Try to extract karat number (e.g., "22K" -> "22k")
    final karatMatch = RegExp(r'(\d+)\s*k').firstMatch(purityLower);
    if (karatMatch != null) {
      final karatKey = '${karatMatch.group(1)}k';
      if (pricing[metalTypeLower]!.containsKey(karatKey)) {
        return pricing[metalTypeLower]![karatKey];
      }
    }
    
    // Try numeric purity (e.g., "850", "925")
    final numericMatch = RegExp(r'^(\d+)').firstMatch(purityLower);
    if (numericMatch != null) {
      final numericKey = numericMatch.group(1)!;
      if (pricing[metalTypeLower]!.containsKey(numericKey)) {
        return pricing[metalTypeLower]![numericKey];
      }
    }
    
    debugPrint('⚠️ Rate not found for $metalType $purity');
    debugPrint('   Available purities: ${pricing[metalTypeLower]!.keys.join(", ")}');
    return null;
  }

  Future<void> clearOldPlaceholderUrls() async {
    final c = _client;
    if (c == null) return;
    
    try {
      debugPrint('=== CLEARING INVALID IMAGE URLS ===');
      
      // Update all products with old placeholder URLs to have null image_url
      await c.from('products').update({'image_url': null}).ilike('image_url', '%via.placeholder.com%');
      debugPrint('Cleared all old placeholder URLs from database');
      
      // Also clear mock storage URLs
      await c.from('products').update({'image_url': null}).ilike('image_url', '%mock-storage.example.com%');
      debugPrint('Cleared all mock storage URLs from database');
      
      // Clear any URLs containing 'example.com'
      await c.from('products').update({'image_url': null}).ilike('image_url', '%example.com%');
      debugPrint('Cleared all example.com URLs from database');
      
      debugPrint('✅ All invalid image URLs cleared successfully!');
    } catch (e) {
      debugPrint('Error clearing old placeholder URLs: $e');
    }
  }

  Future<void> clearOldPlaceholderUrlsFromLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final localProductsJson = prefs.getStringList('local_products') ?? [];
      
      if (localProductsJson.isEmpty) return;
      
      final products = localProductsJson.map((json) {
        return jsonDecode(json) as Map<String, dynamic>;
      }).toList();
      
      bool needsUpdate = false;
      for (var product in products) {
        if (product['image_url'] != null && product['image_url'].toString().contains('via.placeholder.com')) {
          product['image_url'] = null;
          needsUpdate = true;
        }
      }
      
      if (needsUpdate) {
        final updatedJson = products.map((product) => jsonEncode(product)).toList();
        await prefs.setStringList('local_products', updatedJson);
        debugPrint('Cleared all old placeholder URLs from local storage');
      }
    } catch (e) {
      debugPrint('Error clearing old placeholder URLs from local storage: $e');
    }
  }

  Future<List<Map<String, dynamic>>> getLocalProducts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final localProductsJson = prefs.getStringList('local_products') ?? [];
      
      final products = localProductsJson.map((json) {
        return jsonDecode(json) as Map<String, dynamic>;
      }).toList();
      
      // Debug: Check for old placeholder URLs and update local storage
      bool needsUpdate = false;
      for (var product in products) {
        if (product['image_url'] != null && product['image_url'].toString().contains('via.placeholder.com')) {
          debugPrint('Found local product with old placeholder URL: ${product['name']} - ${product['image_url']}');
          // Set image_url to null to avoid network errors
          product['image_url'] = null;
          needsUpdate = true;
        }
      }
      
      // Update local storage if needed
      if (needsUpdate) {
        try {
          final updatedJson = products.map((product) => jsonEncode(product)).toList();
          await prefs.setStringList('local_products', updatedJson);
          debugPrint('Updated local storage to remove old placeholder URLs');
        } catch (e) {
          debugPrint('Error updating local storage: $e');
        }
      }
      
      return products;
    } catch (e) {
      debugPrint('Error loading local products: $e');
      return [];
    }
  }

  Future<void> upsertProduct(Map<String, dynamic> product) async {
    final c = _client;
    if (c == null) return;
    
    try {
      // Try to insert the product directly
      debugPrint('Attempting to insert product: ${product['name']}');
      await c.from('products').insert(product);
      debugPrint('Product inserted successfully: ${product['name']}');
    } catch (e) {
      debugPrint('Error inserting product: $e');
      // If column doesn't exist error, try without interest rate fields
      if (e.toString().contains('interest_rate') || e.toString().contains('processing_fee_rate') || e.toString().contains('PGRST204')) {
        debugPrint('Interest rate columns not found, trying without them...');
        
        // Create product without interest rate fields
        final productWithoutRates = {
          'id': product['id'],
          'name': product['name'],
          'description': product['description'],
          'category': product['category'],
          'price': product['price'],
          'stock': product['stock'],
          'merchant_id': product['merchant_id'],
          'is_active': product['is_active'],
          'image_url': product['image_url'],
          'created_at': product['created_at'],
          'updated_at': product['updated_at'],
        };
        
        try {
          await c.from('products').insert(productWithoutRates);
          debugPrint('Product inserted without interest rate fields');
        } catch (e2) {
          debugPrint('Insert without rates failed, trying minimal fields: $e2');
          
          // Try with minimal fields
          final minimalProduct = {
            'name': product['name'],
            'description': product['description'],
            'category': product['category'],
            'price': product['price'],
            'stock': product['stock'],
            'merchant_id': product['merchant_id'],
            'is_active': true,
          };
          
          try {
            await c.from('products').insert(minimalProduct);
            debugPrint('Product inserted with minimal fields');
          } catch (e3) {
            debugPrint('All Supabase attempts failed, using local storage: $e3');
            await _saveProductLocally(product);
          }
        }
      }
      // If RLS error, try with minimal required fields only
      else if (e.toString().contains('row-level security') || e.toString().contains('42501')) {
        debugPrint('RLS error detected, trying minimal fields approach...');
        
        // Create a minimal product without problematic fields
        final minimalProduct = {
          'name': product['name'],
          'description': product['description'],
          'category': product['category'],
          'price': product['price'],
          'stock': product['stock'],
          'interest_rate': product['interest_rate'] ?? 10.0,
          'processing_fee_rate': product['processing_fee_rate'] ?? 2.0,
          'merchant_id': product['merchant_id'], // Include merchant ID
          'is_active': true,
          'created_at': DateTime.now().toIso8601String(),
        };
        
        try {
          await c.from('products').insert(minimalProduct);
          debugPrint('Product inserted with minimal fields');
        } catch (e2) {
          debugPrint('Minimal insert failed, trying without timestamps: $e2');
          
          // Try without timestamps
          final basicProduct = {
            'name': product['name'],
            'description': product['description'],
            'category': product['category'],
            'price': product['price'],
            'stock': product['stock'],
            'interest_rate': product['interest_rate'] ?? 10.0,
            'processing_fee_rate': product['processing_fee_rate'] ?? 2.0,
            'merchant_id': product['merchant_id'], // Include merchant ID
            'is_active': true,
          };
          
          try {
            await c.from('products').insert(basicProduct);
            debugPrint('Product inserted with basic fields only');
          } catch (e3) {
            debugPrint('All Supabase attempts failed, using local storage: $e3');
            await _saveProductLocally(product);
          }
        }
      } else {
        rethrow;
      }
    }
  }

  Future<void> updateProduct(Map<String, dynamic> product) async {
    final c = _client;
    if (c == null) return;
    if (product['id'] == null) {
      debugPrint('updateProduct called without id');
      return;
    }
    try {
      await c.from('products').update(product).eq('id', product['id']);
      debugPrint('✅ Product updated: ${product['id']}');
    } catch (e) {
      debugPrint('Error updating product: $e');
      // Try minimal fields when schema mismatch occurs
      if (e.toString().contains('PGRST204')) {
        final minimal = <String, dynamic>{
          'name': product['name'],
          'description': product['description'],
          'category': product['category'],
          'price': product['price'],
          'stock': product['stock'] ?? product['stock_quantity'],
          'image_url': product['image_url'],
          'updated_at': DateTime.now().toIso8601String(),
        };
        try {
          await c.from('products').update(minimal).eq('id', product['id']);
          debugPrint('✅ Product updated with minimal fields');
          return;
        } catch (e2) {
          debugPrint('Minimal update failed: $e2');
          rethrow;
        }
      } else {
        rethrow;
      }
    }
  }

  Future<void> _saveProductLocally(Map<String, dynamic> product) async {
    try {
      // Save product to local storage as fallback
      final prefs = await SharedPreferences.getInstance();
      final existingProducts = prefs.getStringList('local_products') ?? [];
      
      // Add new product to the list
      final productJson = jsonEncode(product);
      existingProducts.add(productJson);
      
      // Save back to local storage
      await prefs.setStringList('local_products', existingProducts);
      debugPrint('Product saved locally as fallback');
    } catch (e) {
      debugPrint('Error saving product locally: $e');
      rethrow;
    }
  }

  Future<void> deleteProduct(String id) async {
    final c = _client;
    if (c == null) {
      debugPrint('Supabase client is null, cannot delete product');
      return;
    }
    
    try {
      // Delete from Supabase
    await c.from('products').delete().eq('id', id);
      debugPrint('Product deleted from Supabase: $id');
      
      // Also delete from local storage if it exists
      await _deleteProductLocally(id);
    } catch (e) {
      debugPrint('Error deleting product from Supabase: $e');
      // Try to delete from local storage as fallback
      await _deleteProductLocally(id);
    }
  }

  Future<void> _deleteProductLocally(String productId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final existingProducts = prefs.getStringList('local_products') ?? [];
      
      // Remove the product with the given ID
      final updatedProducts = existingProducts.where((productJson) {
        try {
          final product = jsonDecode(productJson) as Map<String, dynamic>;
          return product['id'] != productId;
        } catch (e) {
          return true; // Keep invalid JSON entries
        }
      }).toList();
      
      // Save back to local storage
      await prefs.setStringList('local_products', updatedProducts);
      debugPrint('Product deleted from local storage: $productId');
    } catch (e) {
      debugPrint('Error deleting product from local storage: $e');
    }
  }

  // Debug method to check all products in database
  Future<void> debugCheckAllProducts() async {
    final c = _client;
    if (c == null) {
      debugPrint('Supabase client is null, cannot check products');
      return;
    }
    
    try {
      debugPrint('=== DEBUG: CHECKING ALL PRODUCTS ===');
      final res = await c.from('products').select('*');
      final products = (res as List).cast<Map<String, dynamic>>();
      debugPrint('Total products in database: ${products.length}');
      
      for (var product in products) {
        debugPrint('Product: ${product['name']} - ID: ${product['id']} - Active: ${product['is_active']} - Merchant: ${product['merchant_id']}');
      }
    } catch (e) {
      debugPrint('Error checking all products: $e');
    }
  }

  // Test method to add a sample product
  Future<void> addTestProduct() async {
    final c = _client;
    if (c == null) {
      debugPrint('Supabase client is null, cannot add test product');
      return;
    }
    
    try {
      debugPrint('=== ADDING TEST PRODUCT ===');
      
      // Generate proper UUIDs
      const uuid = Uuid();
      final productId = uuid.v4();
      final merchantId = uuid.v4();
      
      final testProduct = {
        'id': productId,
        'name': 'Test Gold Ring',
        'description': 'Test Description',
        'category': 'Gold',
        'price': 50000.0,
        'stock': 5,
        'merchant_id': merchantId,
        'is_active': true,
        'image_url': null,
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      };
      
      debugPrint('Test product data: $testProduct');
      await c.from('products').insert(testProduct);
      debugPrint('✅ Test product added successfully!');
    } catch (e) {
      debugPrint('❌ Error adding test product: $e');
    }
  }

  // Test method to add a sample product with image
  Future<void> addTestProductWithImage() async {
    final c = _client;
    if (c == null) {
      debugPrint('Supabase client is null, cannot add test product');
      return;
    }
    
    try {
      debugPrint('=== ADDING TEST PRODUCT WITH IMAGE ===');
      
      // Generate proper UUIDs
      const uuid = Uuid();
      final productId = uuid.v4();
      final merchantId = uuid.v4();
      
      // Use a sample image URL (you can replace this with a real image URL)
      final sampleImageUrl = 'https://images.unsplash.com/photo-1515562141207-7a88fb7ce338?w=400&h=400&fit=crop';
      
      final testProduct = {
        'id': productId,
        'name': 'Beautiful Gold Ring',
        'description': 'A stunning gold ring with diamond accents',
        'category': 'Gold',
        'price': 75000.0,
        'stock': 3,
        'merchant_id': merchantId,
        'is_active': true,
        'image_url': sampleImageUrl,
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      };
      
      debugPrint('Test product with image data: $testProduct');
      await c.from('products').insert(testProduct);
      debugPrint('✅ Test product with image added successfully!');
    } catch (e) {
      debugPrint('❌ Error adding test product with image: $e');
    }
  }

  // Method to add multiple test products with real images
  Future<void> addTestProductsWithImages() async {
    final c = _client;
    if (c == null) {
      debugPrint('Supabase client is null, cannot add test products');
      return;
    }
    
    try {
      debugPrint('=== ADDING TEST PRODUCTS WITH IMAGES ===');
      
      const uuid = Uuid();
      final merchantId = uuid.v4();
      
      final testProducts = [
        {
          'id': uuid.v4(),
          'name': 'Diamond Necklace',
          'description': 'Elegant diamond necklace for special occasions',
          'category': 'Diamond',
          'price': 150000.0,
          'stock': 2,
          'merchant_id': merchantId,
          'is_active': true,
          'image_url': 'https://images.unsplash.com/photo-1515562141207-7a88fb7ce338?w=400&h=400&fit=crop',
          'created_at': DateTime.now().toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
        },
        {
          'id': uuid.v4(),
          'name': 'Silver Ring',
          'description': 'Luxurious silver ring with precious stones',
          'category': 'Silver',
          'price': 200000.0,
          'stock': 1,
          'merchant_id': merchantId,
          'is_active': true,
          'image_url': 'https://images.unsplash.com/photo-1605100804763-247f67b3557e?w=400&h=400&fit=crop',
          'created_at': DateTime.now().toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
        },
        {
          'id': uuid.v4(),
          'name': 'Gold Bracelet',
          'description': 'Classic gold bracelet with intricate design',
          'category': 'Gold',
          'price': 85000.0,
          'stock': 4,
          'merchant_id': merchantId,
          'is_active': true,
          'image_url': 'https://images.unsplash.com/photo-1611591437281-460bfbe1220a?w=400&h=400&fit=crop',
          'created_at': DateTime.now().toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
        },
      ];
      
      for (var product in testProducts) {
        await c.from('products').insert(product);
        debugPrint('✅ Added test product: ${product['name']}');
      }
      
      debugPrint('✅ All test products with images added successfully!');
    } catch (e) {
      debugPrint('❌ Error adding test products with images: $e');
    }
  }

  // Force clear all invalid URLs and add test products
  Future<void> fixProductImagesAndAddTestData() async {
    final c = _client;
    if (c == null) {
      debugPrint('Supabase client is null, cannot fix product images');
      return;
    }
    
    try {
      debugPrint('=== FIXING PRODUCT IMAGES AND ADDING TEST DATA ===');
      
      // Step 1: Clear all invalid URLs
      await clearOldPlaceholderUrls();
      
      // Step 2: Add test products with real images
      await addTestProductsWithImages();
      
      debugPrint('✅ Product images fixed and test data added!');
    } catch (e) {
      debugPrint('❌ Error fixing product images: $e');
    }
  }

  // Immediate fix for mock storage URLs
  Future<void> forceClearMockUrls() async {
    final c = _client;
    if (c == null) {
      debugPrint('Supabase client is null, cannot clear mock URLs');
      return;
    }
    
    try {
      debugPrint('=== FORCE CLEARING MOCK STORAGE URLS ===');
      
      // Get all products first
      final allProducts = await c.from('products').select('*');
      debugPrint('Found ${(allProducts as List).length} products');
      
      // Log current product URLs
      for (var product in (allProducts as List)) {
        debugPrint('Product: ${product['name']} - Image URL: ${product['image_url']}');
      }
      
      // Update all products with mock URLs to have null image_url
      final result = await c.from('products').update({'image_url': null})
          .ilike('image_url', '%mock-storage.example.com%');
      debugPrint('Updated products with mock storage URLs: $result');
      
      // Also clear any URLs containing 'example.com'
      final result2 = await c.from('products').update({'image_url': null})
          .ilike('image_url', '%example.com%');
      debugPrint('Updated products with example.com URLs: $result2');
      
      debugPrint('✅ All mock storage URLs cleared!');
    } catch (e) {
      debugPrint('❌ Error clearing mock URLs: $e');
    }
  }

  // Quick fix method that can be called immediately
  Future<void> quickFixProductImages() async {
    final c = _client;
    if (c == null) {
      debugPrint('Supabase client is null, cannot fix product images');
      return;
    }
    
    try {
      debugPrint('=== QUICK FIX FOR PRODUCT IMAGES ===');
      
      // Step 1: Clear all invalid URLs
      await forceClearMockUrls();
      
      // Step 2: Add a test product with real image immediately
      const uuid = Uuid();
      final testProduct = {
        'id': uuid.v4(),
        'name': 'Beautiful Gold Ring',
        'description': 'A stunning gold ring with diamond accents',
        'category': 'Gold',
        'price': 75000.0,
        'stock': 3,
        'merchant_id': uuid.v4(),
        'is_active': true,
        'image_url': 'https://images.unsplash.com/photo-1515562141207-7a88fb7ce338?w=400&h=400&fit=crop',
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      };
      
      await c.from('products').insert(testProduct);
      debugPrint('✅ Test product with real image added: ${testProduct['name']}');
      
      debugPrint('✅ Quick fix completed!');
    } catch (e) {
      debugPrint('❌ Error in quick fix: $e');
    }
  }

  // Method to verify product storage and retrieval
  Future<void> verifyProductFlow() async {
    final c = _client;
    if (c == null) {
      debugPrint('Supabase client is null, cannot verify product flow');
      return;
    }
    
    try {
      debugPrint('=== VERIFYING PRODUCT FLOW ===');
      
      // 1. Check total products in database
      final allProducts = await c.from('products').select('*');
      debugPrint('📊 Total products in database: ${(allProducts as List).length}');
      
      // 2. Check active products
      final activeProducts = await c.from('products').select('*').eq('is_active', true);
      debugPrint('✅ Active products: ${(activeProducts as List).length}');
      
      // 3. Check products by merchant
      final merchantProducts = await c.from('products').select('*').not('merchant_id', 'is', null);
      debugPrint('🏪 Products with merchant_id: ${(merchantProducts as List).length}');
      
      // 4. Log sample products
      final sampleProducts = (activeProducts as List).take(3).toList();
      for (var product in sampleProducts) {
        debugPrint('📦 Sample: ${product['name']} - Merchant: ${product['merchant_id']} - Active: ${product['is_active']}');
      }
      
      debugPrint('✅ Product flow verification complete!');
    } catch (e) {
      debugPrint('❌ Error verifying product flow: $e');
    }
  }

  // Method to get all products directly (for debugging)
  Future<List<Map<String, dynamic>>?> getAllProductsDirectly() async {
    final c = _client;
    if (c == null) {
      debugPrint('Supabase client is null, cannot get products directly');
      return null;
    }
    
    try {
      debugPrint('=== GETTING ALL PRODUCTS DIRECTLY ===');
      final res = await c.from('products').select('*');
      final products = (res as List).cast<Map<String, dynamic>>();
      debugPrint('📊 Retrieved ${products.length} products directly from database');
      
      for (var product in products) {
        debugPrint('📦 Direct Product: ${product['name']} - Active: ${product['is_active']} - Merchant: ${product['merchant_id']}');
      }
      
      return products;
    } catch (e) {
      debugPrint('❌ Error getting products directly: $e');
      return null;
    }
  }

  // Force add a product with minimal data (bypassing all potential issues)
  Future<void> forceAddTestProduct() async {
    final c = _client;
    if (c == null) {
      debugPrint('Supabase client is null, cannot add test product');
      return;
    }
    
    try {
      debugPrint('=== FORCE ADDING TEST PRODUCT ===');
      
      // Generate proper UUIDs
      const uuid = Uuid();
      final productId = uuid.v4();
      final merchantId = uuid.v4();
      
      // Create minimal product data matching your schema
      final minimalProduct = {
        'id': productId,
        'merchant_id': merchantId,
        'name': 'Force Test Product',
        'description': 'Force added test product',
        'price': 25000.0,
        'category': 'Gold',
        'image_url': null,
        'weight': null,
        'purity': null,
        'is_active': true,
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
        'sku': null,
        'stock_quantity': 1,
        'discount_perc': 0.0,
        'tags': null,
        'metal_type': null,
        'gemstone': null,
        'stock': 1, // Keep both for compatibility
      };
      
      debugPrint('Minimal product data: $minimalProduct');
      
      // Try to insert with minimal data
      await c.from('products').insert(minimalProduct);
      debugPrint('✅ Force test product added successfully!');
      
      // Immediately verify it was added
      await Future.delayed(Duration(seconds: 1));
      final verifyRes = await c.from('products').select('*').eq('id', productId);
      final verifyProducts = (verifyRes as List).cast<Map<String, dynamic>>();
      debugPrint('🔍 Verification: Found ${verifyProducts.length} products with our ID');
      
      if (verifyProducts.isNotEmpty) {
        debugPrint('✅ Product confirmed in database: ${verifyProducts.first['name']}');
      } else {
        debugPrint('❌ Product not found in database after insertion');
      }
      
    } catch (e) {
      debugPrint('❌ Error force adding test product: $e');
      
      // If RLS error, try to disable RLS temporarily
      if (e.toString().contains('row-level security') || e.toString().contains('42501')) {
        debugPrint('🔧 RLS error detected, trying alternative approach...');
        await _addProductWithRLSBypass();
      }
    }
  }

  // Alternative method to add product if RLS is blocking
  Future<void> _addProductWithRLSBypass() async {
    try {
      debugPrint('=== TRYING RLS BYPASS ===');
      
      // Try to add product without merchant_id (might bypass RLS)
      const uuid = Uuid();
      final productId = uuid.v4();
      
      final bypassProduct = {
        'id': productId,
        'merchant_id': null, // Try without merchant_id to bypass RLS
        'name': 'RLS Bypass Product',
        'description': 'Product added with RLS bypass',
        'price': 30000.0,
        'category': 'Gold',
        'image_url': null,
        'weight': null,
        'purity': null,
        'is_active': true,
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
        'sku': null,
        'stock_quantity': 1,
        'discount_perc': 0.0,
        'tags': null,
        'metal_type': null,
        'gemstone': null,
        'stock': 1,
      };
      
      debugPrint('Bypass product data: $bypassProduct');
      
      final c = _client;
      await c?.from('products').insert(bypassProduct);
      debugPrint('✅ RLS bypass product added successfully!');
      
    } catch (e) {
      debugPrint('❌ RLS bypass also failed: $e');
    }
  }

  // Test if RLS fix worked
  Future<void> testRLSFix() async {
    final c = _client;
    if (c == null) {
      debugPrint('Supabase client is null, cannot test RLS fix');
      return;
    }
    
    try {
      debugPrint('=== TESTING RLS FIX ===');
      
      // Try to read products first
      debugPrint('🔍 Testing product read access...');
      final readRes = await c.from('products').select('*').limit(1);
      debugPrint('✅ Read access works: ${(readRes as List).length} products found');
      
      // Try to insert a test product
      debugPrint('🔍 Testing product insert access...');
      const uuid = Uuid();
      final testProduct = {
        'id': uuid.v4(),
        'merchant_id': uuid.v4(),
        'name': 'RLS Fix Test Product',
        'description': 'Testing if RLS fix worked',
        'price': 20000.0,
        'category': 'Gold',
        'image_url': null,
        'weight': null,
        'purity': null,
        'is_active': true,
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
        'sku': null,
        'stock_quantity': 1,
        'discount_perc': 0.0,
        'tags': null,
        'metal_type': null,
        'gemstone': null,
        'stock': 1,
      };
      
      await c.from('products').insert(testProduct);
      debugPrint('✅ Insert access works! Product added successfully');
      
      // Verify the product was added
      final verifyRes = await c.from('products').select('*').eq('name', 'RLS Fix Test Product');
      final verifyProducts = (verifyRes as List).cast<Map<String, dynamic>>();
      debugPrint('🔍 Verification: Found ${verifyProducts.length} test products');
      
      if (verifyProducts.isNotEmpty) {
        debugPrint('✅ RLS FIX SUCCESSFUL! Products can be added and read');
      } else {
        debugPrint('❌ RLS fix verification failed');
      }
      
    } catch (e) {
      debugPrint('❌ RLS fix test failed: $e');
      debugPrint('💡 You need to run the SQL fix script in Supabase');
    }
  }

  // Method to test database connection and permissions
  Future<void> testDatabaseConnection() async {
    final c = _client;
    if (c == null) {
      debugPrint('❌ Supabase client is null');
      return;
    }
    
    try {
      debugPrint('=== TESTING DATABASE CONNECTION ===');
      
      // Test 1: Check if we can access the products table
      debugPrint('🔍 Test 1: Checking products table access...');
      final productsRes = await c.from('products').select('count').limit(1);
      debugPrint('✅ Products table accessible: $productsRes');
      
      // Test 2: Try to get count of products
      debugPrint('🔍 Test 2: Getting product count...');
      final countRes = await c.from('products').select('*');
      debugPrint('📊 Product count result: ${(countRes as List).length}');
      
      // Test 3: Try to get all products
      debugPrint('🔍 Test 3: Getting all products...');
      final allProducts = await c.from('products').select('*');
      debugPrint('📦 All products: ${(allProducts as List).length}');
      
      // Test 4: Try to get active products
      debugPrint('🔍 Test 4: Getting active products...');
      final activeProducts = await c.from('products').select('*').eq('is_active', true);
      debugPrint('✅ Active products: ${(activeProducts as List).length}');
      
      debugPrint('✅ Database connection test complete!');
    } catch (e) {
      debugPrint('❌ Database connection test failed: $e');
    }
  }

  Future<List<Map<String, dynamic>>> fetchLoansByMerchant(String merchantId) async {
    final c = _client;
    if (c == null) return [];
    final res = await c.from('loans').select('*').eq('merchant_id', merchantId).order('created_at', ascending: false);
    return (res as List).cast<Map<String, dynamic>>();
  }

  // Create a new loan application
  Future<void> createLoanApplication(Map<String, dynamic> loanData) async {
    final c = _client;
    if (c == null) return;
    
    try {
      await c.from('loans').insert(loanData);
      debugPrint('✅ Loan application created successfully');
    } catch (e) {
      debugPrint('❌ Error creating loan application: $e');
      
      final errorString = e.toString().toLowerCase();
      if (errorString.contains('row-level security') || 
          errorString.contains('rls') || 
          errorString.contains('42501') ||
          errorString.contains('violates row-level security policy')) {
        debugPrint('❌ RLS Policy Error detected for loans table');
        throw Exception(
          'RLS Policy Error: Cannot create loan application.\n\n'
          'To fix this:\n'
          '1. Open Supabase Dashboard → SQL Editor\n'
          '2. Run the script: FIX_LOANS_RLS.sql\n'
          '3. This will create INSERT policies for loans table\n'
          '4. Try creating your application again\n\n'
          'Error details: $e'
        );
      }
      rethrow;
    }
  }

  // Fetch all loan applications for admin with referrer info
  Future<List<Map<String, dynamic>>> fetchAllLoanApplications() async {
    final c = _client;
    if (c == null) {
      debugPrint('Supabase client is null, cannot fetch loan applications');
      return [];
    }
    
    try {
      debugPrint('Fetching all loan applications with merchant info...');
      
      // First try to fetch with join to merchants table
      try {
        final res = await c.from('loans')
            .select('''
              *,
              merchants:merchant_id (
                id,
                full_name,
                email,
                phone
              )
            ''')
            .order('created_at', ascending: false);
        
        final applications = (res as List).cast<Map<String, dynamic>>();
        debugPrint('✅ Fetched ${applications.length} loan applications with merchant info');
        return applications;
      } catch (joinError) {
        debugPrint('Join failed, fetching without merchant info: $joinError');
        
        // Fallback: fetch without join
        final res = await c.from('loans')
            .select('*')
            .order('created_at', ascending: false);
        
        final applications = (res as List).cast<Map<String, dynamic>>();
        debugPrint('✅ Fetched ${applications.length} loan applications without merchant info');
        return applications;
      }
    } catch (e) {
      debugPrint('❌ Error fetching loan applications: $e');
      return [];
    }
  }

  // Update loan application status
  Future<void> updateLoanApplicationStatus(String applicationId, String status, {String? rejectionReason, String? approvedBy}) async {
    final c = _client;
    if (c == null) return;
    
    try {
      // Helper to persist a notification for the applicant (so they see it on their device)
      Future<void> _saveNotificationForApplicant({
        required String userId,
        required String title,
        required String message,
        String type = 'info',
      }) async {
        try {
          await c.from('notifications').insert({
            'user_id': userId,
            'title': title,
            'message': message,
            'type': type,
            'is_read': false,
            'created_at': DateTime.now().toIso8601String(),
          });
          debugPrint('✅ Saved notification for applicant: $userId');
        } catch (e) {
          debugPrint('⚠️ Failed to save applicant notification: $e');
        }
      }
      
      // Fetch loan details before updating (for notification)
      Map<String, dynamic>? loanData;
      try {
        final loanResponse = await c.from('loans')
            .select('*')
            .eq('id', applicationId)
            .maybeSingle();
        loanData = loanResponse as Map<String, dynamic>?;
      } catch (e) {
        debugPrint('⚠️ Could not fetch loan details: $e');
      }
      
      final updateData = {
        'status': status,
        'updated_at': DateTime.now().toIso8601String(),
      };
      
      // Add approved_by and approved_at if status is accepted/approved
      if ((status.toLowerCase() == 'accepted' || status.toLowerCase() == 'approved') && approvedBy != null) {
        updateData['approved_by'] = approvedBy;
        updateData['approved_at'] = DateTime.now().toIso8601String();
      }
      
      // Add verified_at if status is verified
      if (status.toLowerCase() == 'verified') {
        updateData['verified_at'] = DateTime.now().toIso8601String();
      }
      
      // Add disbursed_at if status is loan disbursed
      if (status.toLowerCase() == 'loan disbursed' || 
          status.toLowerCase() == 'loan_disbursed' || 
          status.toLowerCase() == 'disbursed') {
        updateData['disbursed_at'] = DateTime.now().toIso8601String();
        updateData['loan_delivery_date'] = DateTime.now().toIso8601String();
      }
      
      // Add delivered_at if status is product delivered
      if (status.toLowerCase() == 'product delivered' || 
          status.toLowerCase() == 'delivered' || 
          status.toLowerCase() == 'completed') {
        updateData['delivered_at'] = DateTime.now().toIso8601String();
        updateData['product_delivery_date'] = DateTime.now().toIso8601String();
      }
      
      // Add rejection reason if status is rejected
      if (status.toLowerCase() == 'rejected' && rejectionReason != null) {
        updateData['rejection_reason'] = rejectionReason;
      }
      
      await c.from('loans')
          .update(updateData)
          .eq('id', applicationId);
      
      debugPrint('✅ Loan application status updated to $status');
      
      // Send notification to user based on status change
      if (loanData != null) {
        try {
          final loanAmount = (loanData['loan_amount'] as num?)?.toDouble() ?? 0.0;
          final applicantUserId = loanData['user_id']?.toString();
          final statusLower = status.toLowerCase();
          
          if (statusLower == 'accepted') {
            // PENDING → ACCEPTED
            await NotificationService.sendLoanAcceptedNotification(
              loanId: applicationId,
              loanAmount: loanAmount,
            );
            if (applicantUserId != null && applicantUserId.isNotEmpty) {
              await _saveNotificationForApplicant(
                userId: applicantUserId,
                title: 'Application Accepted',
                message: 'Your application of ₹${loanAmount.toStringAsFixed(0)} is accepted. Please upload additional documents to proceed.',
                type: 'success',
              );
            }
            // Show push notification
            await PushNotificationService.showLocalNotification(
              title: 'Transaction Accepted! ✅',
              body: 'Your transaction of ₹${loanAmount.toStringAsFixed(0)} is accepted. Please upload additional documents to proceed.',
            );
            // Show popup dialog
            await NotificationPopupService.showApplicationAcceptedPopup(
              applicationId: applicationId,
              loanAmount: loanAmount,
            );
            debugPrint('✅ Notification sent for loan acceptance');
          } else if (statusLower == 'verified') {
            // ACCEPTED → VERIFIED
            await NotificationService.sendLoanVerifiedNotification(
              loanId: applicationId,
              loanAmount: loanAmount,
            );
            // Show push notification
            await PushNotificationService.showLocalNotification(
              title: 'Transaction Verified! ✓',
              body: 'Your transaction of ₹${loanAmount.toStringAsFixed(0)} has been verified. Loan disbursement will be processed soon.',
            );
            // Show popup dialog
            await NotificationPopupService.showApplicationVerifiedPopup(
              applicationId: applicationId,
              loanAmount: loanAmount,
            );
            debugPrint('✅ Notification sent for loan verification');
          } else if (statusLower == 'loan disbursed' || statusLower == 'loan_disbursed' || statusLower == 'disbursed') {
            // VERIFIED → LOAN DISBURSEMENT
            await NotificationService.sendLoanDisbursedNotification(
              loanId: applicationId,
              loanAmount: loanAmount,
            );
            // Get delivery dates from loan data
            final productDeliveryDate = loanData['product_delivery_date']?.toString() ?? 
                                       loanData['delivery_date']?.toString();
            final loanDeliveryDate = loanData['loan_delivery_date']?.toString() ?? 
                                    loanData['disbursement_date']?.toString();
            
            // Show push notification
            await PushNotificationService.showLocalNotification(
              title: 'Loan Disbursed! 💰',
              body: 'Congratulations! Your loan of ₹${loanAmount.toStringAsFixed(0)} has been disbursed. Check delivery details in the app.',
            );
            // Show popup dialog with delivery details
            await NotificationPopupService.showLoanDisbursedPopup(
              applicationId: applicationId,
              loanAmount: loanAmount,
              productDeliveryDate: productDeliveryDate,
              loanDeliveryDate: loanDeliveryDate,
            );
            debugPrint('✅ Notification sent for loan disbursement');
            if (applicantUserId != null && applicantUserId.isNotEmpty) {
              await _saveNotificationForApplicant(
                userId: applicantUserId,
                title: 'Loan Disbursed',
                message: 'Your loan of ₹${loanAmount.toStringAsFixed(0)} has been disbursed to your account.',
                type: 'success',
              );
            }
          } else if (statusLower == 'product delivered' || statusLower == 'delivered' || statusLower == 'completed') {
            // LOAN DISBURSED → PRODUCT DELIVERED
            // Get product name from loan data
            String? productName;
            try {
              if (loanData['product_id'] != null) {
                final productResponse = await c.from('products')
                    .select('name')
                    .eq('id', loanData['product_id'])
                    .maybeSingle();
                if (productResponse != null) {
                  productName = productResponse['name']?.toString();
                }
              }
            } catch (e) {
              debugPrint('⚠️ Could not fetch product name: $e');
            }
            
            final deliveryDate = loanData['product_delivery_date']?.toString() ?? 
                               loanData['delivery_date']?.toString() ??
                               DateTime.now().toIso8601String();
            
            await NotificationService.sendProductDeliveredNotification(
              loanId: applicationId,
              loanAmount: loanAmount,
              productName: productName,
              deliveryDate: deliveryDate,
            );
            
            // Show push notification
            await PushNotificationService.showLocalNotification(
              title: 'Product Delivered! 📦',
              body: productName != null
                  ? 'Great news! Your product "$productName" has been delivered. Enjoy your purchase!'
                  : 'Great news! Your product has been delivered. Enjoy your purchase!',
            );
            
            debugPrint('✅ Notification sent for product delivery');
            if (applicantUserId != null && applicantUserId.isNotEmpty) {
              await _saveNotificationForApplicant(
                userId: applicantUserId,
                title: 'Product Delivered',
                message: 'Your product has been delivered. Enjoy your purchase!',
                type: 'success',
              );
            }
          } else if (statusLower == 'approved') {
            // Legacy: approved status (same as accepted)
            await NotificationService.sendLoanApprovedNotification(
              loanId: applicationId,
              loanAmount: loanAmount,
              approvalDate: DateTime.now().toIso8601String(),
            );
            debugPrint('✅ Notification sent for loan approval');
            if (applicantUserId != null && applicantUserId.isNotEmpty) {
              await _saveNotificationForApplicant(
                userId: applicantUserId,
                title: 'Application Approved',
                message: 'Your application of ₹${loanAmount.toStringAsFixed(0)} is approved.',
                type: 'success',
              );
            }
          } else if (statusLower == 'rejected') {
            await NotificationService.sendLoanRejectedNotification(
              loanId: applicationId,
              loanAmount: loanAmount,
              rejectionReason: rejectionReason ?? 'Application did not meet the required criteria',
              rejectedBy: approvedBy ?? 'Admin',
            );
            debugPrint('✅ Notification sent for loan rejection');
            if (applicantUserId != null && applicantUserId.isNotEmpty) {
              await _saveNotificationForApplicant(
                userId: applicantUserId,
                title: 'Application Rejected',
                message: rejectionReason ?? 'Application did not meet the required criteria',
                type: 'error',
              );
            }
          }
        } catch (e) {
          debugPrint('⚠️ Error sending notification: $e');
          // Don't fail the status update if notification fails
        }
      }
      
      // Legacy code for backward compatibility - remove if not needed
      if (loanData != null && (status.toLowerCase() == 'accepted' || status.toLowerCase() == 'approved')) {
        try {
          final loanAmount = (loanData['loan_amount'] as num?)?.toDouble() ?? 0.0;
          
          await NotificationService.sendLoanApprovedNotification(
            loanId: applicationId,
            loanAmount: loanAmount,
            approvalDate: DateTime.now().toIso8601String(),
          );
          debugPrint('✅ Notification sent for loan approval');
        } catch (e) {
          debugPrint('⚠️ Error sending notification: $e');
          // Don't fail the status update if notification fails
        }
      } else if (loanData != null && status.toLowerCase() == 'rejected') {
        try {
          final loanAmount = (loanData['loan_amount'] as num?)?.toDouble() ?? 0.0;
          
          await NotificationService.sendLoanRejectedNotification(
            loanId: applicationId,
            loanAmount: loanAmount,
            rejectionReason: rejectionReason ?? 'Application did not meet the required criteria',
            rejectedBy: approvedBy ?? 'Admin',
          );
          debugPrint('✅ Notification sent for loan rejection');
        } catch (e) {
          debugPrint('⚠️ Error sending rejection notification: $e');
        }
      }
    } catch (e) {
      debugPrint('❌ Error updating loan application status: $e');
      rethrow;
    }
  }
  
  Future<Map<String, dynamic>?> getUserByEmail(String email, {bool forceRefresh = false}) async {
    final c = _client;
    if (c == null) return null;
    
    try {
      final normalizedEmail = email.toLowerCase();
      debugPrint('🔍 Searching for user with email: $normalizedEmail (forceRefresh: $forceRefresh)');
      
      // Try user_profiles table first (this is where the actual user data is stored)
      debugPrint('🔍 Checking user_profiles table...');
      try {
        // Add cache-busting parameter to ensure fresh data
        var query = c.from('user_profiles').select('*').ilike('email', normalizedEmail).limit(1);
        if (forceRefresh) {
          // Add a timestamp to force fresh query (Supabase doesn't cache, but this ensures we get latest)
          query = query;
        }
        final res = await query;
        final list = (res as List).cast<Map<String, dynamic>>();
        if (list.isNotEmpty) {
          debugPrint('✅ Found user in user_profiles with email: $normalizedEmail');
          final userData = _mapUserProfileToUser(list.first);
          debugPrint('🔐 Password hash from user_profiles: ${userData['password_hash']?.toString().substring(0, 20) ?? 'null'}...');
          return userData;
        }
      } catch (e) {
        debugPrint('⚠️ Error querying user_profiles: $e');
      }
      
      // Fallback to users table (for backward compatibility)
      debugPrint('🔍 Trying users table as fallback...');
      try {
        final res = await c
            .from('users')
            .select('*')
            .ilike('email', normalizedEmail)
            .limit(1);
        final list = (res as List).cast<Map<String, dynamic>>();
        if (list.isNotEmpty) {
          debugPrint('✅ Found user in users table with email: $normalizedEmail');
          final userData = list.first;
          debugPrint('🔐 Password hash from users: ${userData['password_hash']?.toString().substring(0, 20) ?? 'null'}...');
          return userData;
        }
      } catch (e) {
        debugPrint('⚠️ Error querying users table: $e');
      }
      
      debugPrint('❌ No user found with email: $normalizedEmail (tried user_profiles and users tables)');
      return null;
    } catch (e) {
      debugPrint('❌ Error fetching user by email: $e');
      return null;
    }
  }

  Future<String?> fetchMerchantPlan(String merchantId) async {
    final c = _client;
    if (c == null) return null;
    
    try {
      // Query by merchant_id, not id (which is the profile PK)
      // And check for 'subscription' field based on other methods
      final res = await c
          .from('merchant_profiles')
          .select('*') // Select all to be safe and debug
          .eq('merchant_id', merchantId)
          .maybeSingle();
      
      if (res != null) {
        debugPrint('✅ Merchant Profile Found: ${res.keys.toList()}');
        debugPrint('   Plan: ${res['subscription_plan']} or ${res['subscription']}');
        // Try 'subscription_plan' first as requested, then 'subscription'
        return (res['subscription_plan'] ?? res['subscription']) as String?;
      }
    } catch (e) {
      debugPrint('Error fetching merchant plan: $e');
    }
    return null;
  }

  // DEBUG HELPER
  Future<List<Map<String, dynamic>>> getAllMerchantPlans() async {
    final c = _client;
    if (c == null) return [];
    
    try {
      final res = await c
          .from('merchant_profiles')
          .select('merchant_id, business_name, owner_name, subscription_plan');
      
      return (res as List).cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint('Error fetching all merchant plans: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>?> getUserByPhone(String phone) async {
    final c = _client;
    if (c == null) return null;
    try {
      // Normalize to digits only for comparison
      final digits = phone.replaceAll(RegExp(r'\D'), '');
      debugPrint('🔍 Searching for user with phone (normalized): $digits');
      
      // Try user_profiles table first (this is where the actual user data is stored)
      debugPrint('🔍 Checking user_profiles table...');
      try {
        // First, let's see what phone numbers actually exist in user_profiles
        debugPrint('📊 Fetching all users from user_profiles to check phone formats...');
        try {
          final allUsersRes = await c.from('user_profiles').select('id, email, phone, full_name').limit(50);
          final allUsers = (allUsersRes as List).cast<Map<String, dynamic>>();
          debugPrint('📊 Found ${allUsers.length} users in user_profiles table');
          for (var user in allUsers) {
            final phoneStr = user['phone']?.toString() ?? 'NULL';
            final emailStr = user['email']?.toString() ?? 'NULL';
            final nameStr = user['full_name']?.toString() ?? 'NULL';
            debugPrint('   User: $nameStr | Email: $emailStr | Phone: "$phoneStr"');
            
            // Check if this phone matches (normalize both for comparison)
            if (phoneStr != 'NULL' && phoneStr.isNotEmpty) {
              final normalizedDbPhone = phoneStr.replaceAll(RegExp(r'\D'), '');
              if (normalizedDbPhone == digits) {
                debugPrint('   ✅ MATCH FOUND! Phone "$phoneStr" matches "$digits"');
              }
            }
          }
        } catch (e2) {
          debugPrint('⚠️ Could not fetch all users for debugging: $e2');
        }
        
        // Try exact match first in user_profiles
        debugPrint('🔍 Trying exact match in user_profiles for phone: $digits');
        var res = await c.from('user_profiles').select('*').eq('phone', digits).limit(1);
        var list = (res as List).cast<Map<String, dynamic>>();
        debugPrint('   Query returned ${list.length} results');
        if (list.isNotEmpty) {
          debugPrint('✅ Found user in user_profiles with exact phone match: ${list.first['email']}');
          // Map user_profiles structure to expected format
          return _mapUserProfileToUser(list.first);
        }
        
        // Try partial match in user_profiles
        debugPrint('🔍 Trying partial match (ilike) in user_profiles for phone: $digits');
        res = await c.from('user_profiles').select('*').ilike('phone', '%$digits%').limit(1);
        list = (res as List).cast<Map<String, dynamic>>();
        debugPrint('   Query returned ${list.length} results');
        if (list.isNotEmpty) {
          debugPrint('✅ Found user in user_profiles with partial phone match: ${list.first['email']}');
          return _mapUserProfileToUser(list.first);
        }
        
        // Try alternative formats in user_profiles
        debugPrint('🔍 Trying alternative phone formats in user_profiles...');
        final formats = [
          '+$digits',
          '+91$digits', // India country code
          '91$digits',
          '$digits',
        ];
        
        for (final format in formats) {
          res = await c.from('user_profiles').select('*').eq('phone', format).limit(1);
          list = (res as List).cast<Map<String, dynamic>>();
          if (list.isNotEmpty) {
            debugPrint('✅ Found user in user_profiles with phone format "$format": ${list.first['email']}');
            return _mapUserProfileToUser(list.first);
          }
        }
      } catch (e) {
        debugPrint('❌ Error querying user_profiles: $e');
        debugPrint('   Error type: ${e.runtimeType}');
        debugPrint('   Error details: ${e.toString()}');
        // Check if it's an RLS/permission error
        final errorStr = e.toString().toLowerCase();
        if (errorStr.contains('permission') || errorStr.contains('policy') || errorStr.contains('rls')) {
          debugPrint('⚠️ This looks like an RLS (Row Level Security) issue!');
          debugPrint('   You may need to disable RLS or add policies to user_profiles table');
        }
      }
      
      // Fallback to users table (for backward compatibility)
      debugPrint('🔍 Trying users table as fallback...');
      try {
        var res = await c.from('users').select('*').eq('phone', digits).limit(1);
        var list = (res as List).cast<Map<String, dynamic>>();
        if (list.isNotEmpty) {
          debugPrint('✅ Found user in users table with exact phone match: ${list.first['email']}');
          return list.first;
        }
        
        res = await c.from('users').select('*').ilike('phone', '%$digits%').limit(1);
        list = (res as List).cast<Map<String, dynamic>>();
        if (list.isNotEmpty) {
          debugPrint('✅ Found user in users table with partial phone match: ${list.first['email']}');
          return list.first;
        }
      } catch (e) {
        debugPrint('⚠️ Error querying users table: $e');
      }
      
      debugPrint('❌ No user found with phone: $digits (tried user_profiles and users tables)');
      return null;
    } catch (e) {
      debugPrint('❌ Error fetching user by phone: $e');
      return null;
    }
  }
  
  /// Map user_profiles table structure to users table structure for compatibility
  Map<String, dynamic> _mapUserProfileToUser(Map<String, dynamic> userProfile) {
    return {
      'id': userProfile['id'] ?? userProfile['user_id'],
      'email': userProfile['email'] ?? '',
      'full_name': userProfile['full_name'] ?? '',
      'phone': userProfile['phone'] ?? '',
      'role': userProfile['role'] ?? 'user',
      'address': userProfile['address'] ?? '',
      'avatar_url': userProfile['avatar_url'] ?? '',
      'is_active': userProfile['is_active'] ?? true,
      'is_first_login': userProfile['is_first_login'] ?? false,
      'password_hash': userProfile['password_hash'],
      'created_at': userProfile['created_at'],
      'updated_at': userProfile['updated_at'],
    };
  }

  Future<void> createUser({
    String? id,
    required String email,
    required String role,
    required String fullName,
    String? phone,
    String? address,
    String? passwordHash, // Add password hash parameter
  }) async {
    // Normalize phone number to digits only for consistent storage
    String? normalizedPhone;
    if (phone != null && phone.isNotEmpty) {
      normalizedPhone = phone.replaceAll(RegExp(r'\D'), '');
      debugPrint('📱 Normalizing phone for storage: "$phone" -> "$normalizedPhone"');
    }
    final c = _client;
    if (c == null) {
      throw Exception('Supabase client not initialized. Please check your Supabase configuration in main.dart');
    }
    
    try {
      final userId = id ?? const Uuid().v4();
      final userData = {
        'id': userId,
        'email': email,
        'role': role,
        'full_name': fullName,
        'phone': normalizedPhone, // Use normalized phone (digits only) for consistent storage
        'address': address,
        'is_active': true,
        'created_at': DateTime.now().toIso8601String(),
      };
      
      // Add password_hash if provided (for new user signups)
      if (passwordHash != null) {
        userData['password_hash'] = passwordHash;
      }
      
      await c.from('users').insert(userData);
      debugPrint('✅ User created in Supabase: $email (ID: $userId)');
    } catch (e) {
      debugPrint('❌ Error creating user: $e');
      final errorString = e.toString().toLowerCase();
      if (errorString.contains('host lookup') || 
          errorString.contains('no address associated') ||
          errorString.contains('failed host lookup') ||
          errorString.contains('socketexception')) {
        throw Exception('Cannot connect to Supabase. Please check:\n1. Your internet connection\n2. Supabase project URL and API key in main.dart\n3. If your Supabase project is active (not paused)');
      }
      if (errorString.contains('duplicate') || errorString.contains('unique')) {
        throw Exception('Email already registered. Please sign in instead.');
      }
      throw Exception('Failed to create user: $e');
    }
  }

  Future<Map<String, dynamic>?> getUserById(String id, {bool forceRefresh = false}) async {
    final c = _client;
    if (c == null) return null;
    
    try {
      debugPrint('🔍 Fetching user by ID: $id (forceRefresh: $forceRefresh)');
      
      // Try user_profiles table first (this is where the actual user data is stored)
      debugPrint('🔍 Checking user_profiles table...');
      try {
        var query = c.from('user_profiles').select('*').eq('id', id).limit(1);
        final profileRes = await query;
        final profileList = (profileRes as List).cast<Map<String, dynamic>>();
        if (profileList.isNotEmpty) {
          debugPrint('✅ Found user in user_profiles with ID: $id');
          final userProfile = profileList.first;
          // Map user_profiles structure to users table structure for compatibility
          return _mapUserProfileToUser(userProfile);
        }
      } catch (e) {
        debugPrint('⚠️ Error querying user_profiles: $e');
      }
      
      // Fallback to users table (for backward compatibility)
      debugPrint('🔍 Trying users table as fallback...');
      try {
        final query = c.from('users').select('*').eq('id', id).limit(1);
        final res = await query;
        final list = (res as List).cast<Map<String, dynamic>>();
        if (list.isNotEmpty) {
          debugPrint('✅ Found user in users table with ID: $id');
          return list.first;
        }
      } catch (e) {
        debugPrint('⚠️ Error querying users table: $e');
      }
      
      // Also try user_profiles by user_id (in case id is users.id)
      debugPrint('🔍 Trying user_profiles by user_id...');
      try {
        var query = c.from('user_profiles').select('*').eq('user_id', id).limit(1);
        final profileRes = await query;
        final profileList = (profileRes as List).cast<Map<String, dynamic>>();
        if (profileList.isNotEmpty) {
          debugPrint('✅ Found user in user_profiles by user_id: $id');
          final userProfile = profileList.first;
          return _mapUserProfileToUser(userProfile);
        }
      } catch (e) {
        debugPrint('⚠️ Error querying user_profiles by user_id: $e');
      }
      
      // Final fallback: Try to get from auth.users via current session
      // But also try to fetch phone from user_profiles/users by email if we have it
      debugPrint('🔍 Trying auth.users via current session...');
      try {
        final session = c.auth.currentSession;
        if (session != null && session.user.id == id) {
          final authUser = session.user;
          final userMetadata = authUser.userMetadata ?? {};
          final appMetadata = authUser.appMetadata ?? {};
          
          debugPrint('✅ Found user in auth.users session with ID: $id');
          debugPrint('   Email: ${authUser.email}');
          debugPrint('   Display Name: ${userMetadata['full_name'] ?? userMetadata['name'] ?? ''}');
          debugPrint('   Phone from metadata: ${userMetadata['phone'] ?? 'null'}');
          
          // Try to get phone from user_profiles/users tables by email (phone is usually stored there, not in auth metadata)
          String? phoneFromDb;
          if (authUser.email != null) {
            try {
              debugPrint('🔍 Attempting to fetch phone from user_profiles/users by email: ${authUser.email}');
              // Try user_profiles first
              final phoneRes = await c.from('user_profiles')
                  .select('phone')
                  .eq('email', authUser.email!.toLowerCase())
                  .limit(1);
              final phoneList = (phoneRes as List).cast<Map<String, dynamic>>();
              if (phoneList.isNotEmpty && phoneList.first['phone'] != null) {
                phoneFromDb = phoneList.first['phone']?.toString();
                debugPrint('✅ Found phone in user_profiles: $phoneFromDb');
              } else {
                // Try users table
                final phoneRes2 = await c.from('users')
                    .select('phone')
                    .eq('email', authUser.email!.toLowerCase())
                    .limit(1);
                final phoneList2 = (phoneRes2 as List).cast<Map<String, dynamic>>();
                if (phoneList2.isNotEmpty && phoneList2.first['phone'] != null) {
                  phoneFromDb = phoneList2.first['phone']?.toString();
                  debugPrint('✅ Found phone in users table: $phoneFromDb');
                }
              }
            } catch (e) {
              debugPrint('⚠️ Error fetching phone from database: $e');
            }
          }
          
          // Map auth.users data to users table structure
          return {
            'id': authUser.id,
            'email': authUser.email ?? '',
            'full_name': userMetadata['full_name'] ?? userMetadata['name'] ?? authUser.userMetadata?['display_name'] ?? '',
            'phone': phoneFromDb ?? userMetadata['phone'] ?? '', // Prefer phone from DB, fallback to metadata
            'role': userMetadata['role'] ?? appMetadata['role'] ?? 'user',
            'address': userMetadata['address'] ?? '',
            'avatar_url': userMetadata['avatar_url'] ?? '',
            'is_active': true,
            'created_at': authUser.createdAt,
            'updated_at': authUser.updatedAt,
          };
        }
      } catch (e) {
        debugPrint('⚠️ Error getting user from auth session: $e');
      }
      
      debugPrint('❌ No user found with ID: $id (tried user_profiles.id, users.id, user_profiles.user_id, and auth.users session)');
      return null;
    } catch (e) {
      debugPrint('❌ Error fetching user by ID: $e');
      return null;
    }
  }

  /// Update user's password hash in Supabase
  /// Updates both users and user_profiles tables to ensure consistency
  Future<void> updateUserPasswordHash(String userId, String passwordHash) async {
    final c = _client;
    if (c == null) {
      throw Exception('Supabase client not initialized');
    }
    
    try {
      final updatedAt = DateTime.now().toIso8601String();
      
      // Update users table - verify the update actually happened
      var usersUpdateResult = await c.from('users')
          .update({
            'password_hash': passwordHash,
            'updated_at': updatedAt,
          })
          .eq('id', userId)
          .select();
      
      // Verify the update succeeded
      if (usersUpdateResult == null || (usersUpdateResult is List && usersUpdateResult.isEmpty)) {
        debugPrint('❌ CRITICAL: No rows updated in users table! RLS policy may be blocking UPDATE.');
        throw Exception('Password update failed: No rows updated in users table. This may be due to RLS policies blocking UPDATE operations.');
      }
      
      final usersUpdatedRow = (usersUpdateResult as List).first as Map<String, dynamic>;
      final usersUpdatedHash = usersUpdatedRow['password_hash']?.toString();
      if (usersUpdatedHash != passwordHash) {
        debugPrint('❌ CRITICAL: Password hash mismatch in users table after update!');
        debugPrint('   Expected: ${passwordHash.substring(0, 20)}...');
        debugPrint('   Got: ${usersUpdatedHash?.substring(0, 20) ?? 'null'}...');
        throw Exception('Password update verification failed in users table');
      }
      
      debugPrint('✅ Password hash updated and verified in users table for user: $userId');
      
      // Also update user_profiles table (this is checked first by getUserByEmail)
      // This is CRITICAL - getUserByEmail checks user_profiles first!
      bool userProfilesUpdated = false;
      try {
        // Try updating by id first
        var updateResult = await c.from('user_profiles')
            .update({
              'password_hash': passwordHash,
              'updated_at': updatedAt,
            })
            .eq('id', userId)
            .select();
        
        // If no rows updated, try by user_id
        if (updateResult == null || (updateResult is List && updateResult.isEmpty)) {
          debugPrint('⚠️ No rows found with id=$userId, trying user_id...');
          updateResult = await c.from('user_profiles')
              .update({
                'password_hash': passwordHash,
                'updated_at': updatedAt,
              })
              .eq('user_id', userId)
              .select();
        }
        
        // Verify the update succeeded
        if (updateResult != null && updateResult is List && updateResult.isNotEmpty) {
          final updatedRow = updateResult.first as Map<String, dynamic>;
          final updatedHash = updatedRow['password_hash']?.toString();
          if (updatedHash == passwordHash) {
            debugPrint('✅ Password hash verified in user_profiles table for user: $userId');
            userProfilesUpdated = true;
          } else {
            debugPrint('❌ CRITICAL: Password hash mismatch in user_profiles after update!');
            debugPrint('   Expected: ${passwordHash.substring(0, 20)}...');
            debugPrint('   Got: ${updatedHash?.substring(0, 20) ?? 'null'}...');
            throw Exception('Password hash verification failed in user_profiles table');
          }
        } else {
          debugPrint('⚠️ No rows updated in user_profiles - checking if user exists...');
          // Check if user exists in user_profiles - if yes, this is an error
          try {
            final checkResult = await c.from('user_profiles')
                .select('id')
                .or('id.eq.$userId,user_id.eq.$userId')
                .limit(1);
            if (checkResult != null && checkResult is List && checkResult.isNotEmpty) {
              debugPrint('❌ CRITICAL: User exists in user_profiles but UPDATE returned 0 rows!');
              debugPrint('   This likely means RLS policies are blocking UPDATE operations.');
              throw Exception('Password update failed: User exists in user_profiles but UPDATE was blocked. Check RLS policies.');
            } else {
              debugPrint('ℹ️ User does not exist in user_profiles - users table update is sufficient');
            }
          } catch (checkError) {
            // If check fails, assume user doesn't exist
            debugPrint('ℹ️ Could not verify user_profiles existence: $checkError');
          }
        }
      } catch (e) {
        debugPrint('❌ ERROR: Could not update password_hash in user_profiles: $e');
        // Only throw if we're sure the user exists in user_profiles
        // For now, log the error but don't fail - users table update is sufficient
        // However, this means login might still use old password if user_profiles exists
        debugPrint('⚠️ WARNING: Password update in user_profiles failed. Login might use old password if user_profiles exists.');
      }
      
      // If user_profiles update failed but user exists there, this is a critical error
      if (!userProfilesUpdated) {
        // Check if user actually exists in user_profiles
        try {
          final checkResult = await c.from('user_profiles')
              .select('id')
              .or('id.eq.$userId,user_id.eq.$userId')
              .limit(1);
          if (checkResult != null && checkResult is List && checkResult.isNotEmpty) {
            // User exists in user_profiles but update failed - log warning but don't throw
            // The users table update succeeded, which is the fallback
            debugPrint('⚠️ WARNING: User exists in user_profiles but password update failed there');
            debugPrint('   Password was updated in users table, which should work for login');
            debugPrint('   If login fails, the user_profiles table may need manual update');
          } else {
            debugPrint('ℹ️ User does not exist in user_profiles - users table update is sufficient');
          }
        } catch (checkError) {
          // Ignore check errors - user might not exist in user_profiles
          debugPrint('ℹ️ Could not check user_profiles existence: $checkError');
        }
      }
      
      debugPrint('✅ Password hash update completed for user: $userId');
      debugPrint('   - users table: ✅ Updated');
      debugPrint('   - user_profiles table: ${userProfilesUpdated ? "✅ Updated" : "⚠️ Not updated (may not exist)"}');
    } catch (e) {
      debugPrint('❌ Error updating password hash: $e');
      throw Exception('Failed to update password hash: $e');
    }
  }

  Future<void> updateUserProfile(String id, {String? fullName, String? phone, String? address, String? avatarUrl}) async {
    final c = _client;
    if (c == null) {
      throw Exception('Supabase client not initialized');
    }
    
    final payload = <String, dynamic>{};
    if (fullName != null) payload['full_name'] = fullName;
    if (phone != null) payload['phone'] = phone;
    if (address != null) payload['address'] = address;
    if (avatarUrl != null) payload['avatar_url'] = avatarUrl;
    if (payload.isEmpty) {
      debugPrint('⚠️ updateUserProfile called with no fields to update');
      return;
    }
    
    // Add updated_at timestamp
    payload['updated_at'] = DateTime.now().toIso8601String();
    
    try {
      final response = await c.from('users').update(payload).eq('id', id).select();
      debugPrint('✅ User profile updated in Supabase: $id');
      debugPrint('   Updated fields: ${payload.keys.join(", ")}');
      debugPrint('   Update response: $response');
      
      // Verify the update by checking the response
      if (response != null && response is List && response.isNotEmpty) {
        final updatedRow = response.first as Map<String, dynamic>;
        final updatedAvatarUrl = updatedRow['avatar_url'] as String?;
        debugPrint('   Verified avatar_url in response: $updatedAvatarUrl');
        if (avatarUrl != null && updatedAvatarUrl != avatarUrl) {
          debugPrint('⚠️ WARNING: avatar_url mismatch! Sent: $avatarUrl, Received: $updatedAvatarUrl');
        }
      }
    } catch (e) {
      debugPrint('❌ Error updating user profile in Supabase: $e');
      throw Exception('Failed to update profile: $e');
    }
  }

  Future<int> countUsersByRole(String role) async {
    final c = _client;
    if (c == null) return 0;
    final res = await c.from('users').select('id').eq('role', role).limit(1);
    final list = (res as List).cast<Map<String, dynamic>>();
    return list.length; // 0 if none, 1 if at least one exists
  }

  // Document storage methods - Simplified and error-free
  String _generateMockDocumentUrl(String applicantName, String documentType) {
      final timestamp = DateTime.now().millisecondsSinceEpoch;
    return 'https://mock-storage.example.com/documents/${applicantName.replaceAll(' ', '_')}_${documentType}_$timestamp.jpg';
  }

  Future<List<Map<String, dynamic>>> getDocumentsByApplicant(String applicantName) async {
    // Return empty list since we're using mock URLs
    // This prevents any database schema issues
    debugPrint('Getting documents for $applicantName (mock implementation)');
      return [];
  }

  Future<void> createLoanReferral({
    required String applicantName,
    required double loanAmount,
    required String phone,
    required String email,
    required String merchantId,
  }) async {
    final c = _client;
    if (c == null) return;
    
    try {
      await c.from('referrals').insert({
        'applicant_name': applicantName,
        'loan_amount': loanAmount,
        'phone': phone,
        'email': email,
        'merchant_id': merchantId,
        'status': 'pending',
      });
    } catch (e) {
      throw Exception('Failed to create loan referral: $e');
    }
  }

  Future<void> deleteDocument(String documentId) async {
    // Mock implementation - no database operations needed
    debugPrint('Deleting document $documentId (mock implementation)');
  }


  Future<List<Map<String, dynamic>>> getLoanReferrals(String merchantId) async {
    final c = _client;
    if (c == null) return [];
    
    try {
      final res = await c
          .from('referrals')
          .select('*')
          .eq('merchant_id', merchantId)
          .order('created_at', ascending: false);
      
      return (res as List).cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint('Error fetching loan referrals: $e');
      return [];
    }
  }

  Future<void> updateReferralStatus(String referralId, String status) async {
    final c = _client;
    if (c == null) return;
    
    try {
      await c
          .from('referrals')
          .update({'status': status})
          .eq('id', referralId);
    } catch (e) {
      debugPrint('Error updating referral status: $e');
    }
  }

  // Get all loan applications for NBFC admin
  Future<List<Map<String, dynamic>>> getAllLoanApplications() async {
    final c = _client;
    if (c == null) return [];
    
    try {
      final res = await c
          .from('loans')
          .select('*')
          .order('created_at', ascending: false);
      
      final applications = (res as List).cast<Map<String, dynamic>>();
      
      // Format the data to match your Supabase schema and ensure consistent field names for the admin screen
      return applications.map((app) {
        final formattedApp = Map<String, dynamic>.from(app);
        
        // Map fields from your actual schema to display names
        formattedApp['applicantName'] = 'User ID: ${app['user_id'] ?? 'N/A'}';
        formattedApp['email'] = 'N/A'; // Email not in your schema
        formattedApp['phone'] = 'N/A'; // Phone not in your schema
        formattedApp['loan_amount'] = app['loan_amount'] ?? 0;
        formattedApp['status'] = app['status'] ?? 'pending';
        formattedApp['created_at'] = app['created_at'] ?? DateTime.now().toIso8601String();
        
        // Add product name if available
        if (app['product_id'] != null) {
          formattedApp['productName'] = 'Product ID: ${app['product_id']}';
        } else {
          formattedApp['productName'] = 'Direct Application';
        }
        
        // Add additional fields from your schema
        formattedApp['pan_number'] = app['pan_number'] ?? 'N/A';
        formattedApp['aadhaar_number'] = app['aadhaar_number'] ?? 'N/A'; // Use correct column name
        formattedApp['bank_name'] = app['bank_name'] ?? 'N/A';
        formattedApp['account_number'] = app['account_number'] ?? 'N/A'; // Use correct column name
        formattedApp['ifsc_code'] = app['ifsc_code'] ?? 'N/A';
        formattedApp['tenure'] = app['tenure'] ?? 0;
        
        return formattedApp;
      }).toList();
    } catch (e) {
      debugPrint('Error fetching all loan applications: $e');
      return [];
    }
  }

  // Get loan applications by status
  Future<List<Map<String, dynamic>>> getLoanApplicationsByStatus(String status) async {
    final c = _client;
    if (c == null) return [];
    
    try {
      final res = await c
          .from('loans')
          .select('*')
          .eq('status', status)
          .order('created_at', ascending: false);
      
      return (res as List).cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint('Error fetching loan applications by status: $e');
      return [];
    }
  }

  // Get loan applications by user
  Future<List<Map<String, dynamic>>> getUserLoanApplications(String userEmail) async {
    final c = _client;
    if (c == null) return [];
    
    try {
      // First get the user by email to get their ID
      final user = await getUserByEmail(userEmail);
      if (user == null) {
        debugPrint('User not found for email: $userEmail');
        return [];
      }
      
      // Then get loan applications by user_id
      final res = await c
          .from('loans')
          .select('*')
          .eq('user_id', user['id'])
          .order('created_at', ascending: false);
      
      return (res as List).cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint('Error fetching user loan applications: $e');
      return [];
    }
  }

  // Get a single loan application by ID
  // Checks both loans and product_loans tables
  Future<Map<String, dynamic>?> getLoanApplicationById(String applicationId) async {
    final c = _client;
    if (c == null) return null;
    
    try {
      // First try loans table
      try {
        final loanRes = await c
            .from('loans')
            .select('*')
            .eq('id', applicationId)
            .maybeSingle();
        
        if (loanRes != null) {
          final loan = (loanRes as Map<String, dynamic>);
          // Normalize field names
          if (loan['tenure_months'] == null && loan['tenure'] != null) {
            loan['tenure_months'] = loan['tenure'];
          }
          if (loan['product_name'] == null) {
            loan['product_name'] = 'General Loan';
          }
          loan['loan_type'] = 'general';
          return loan;
        }
      } catch (e) {
        debugPrint('⚠️ Loan not found in loans table: $e');
      }
      
      // Then try product_loans table
      try {
        final productLoanRes = await c
            .from('product_loans')
            .select('*, products(image_url, name)')
            .eq('id', applicationId)
            .maybeSingle();
        
        if (productLoanRes != null) {
          final productLoan = (productLoanRes as Map<String, dynamic>);
          
          // Extract product details
          if (productLoan['products'] != null) {
            final products = productLoan['products'];
            Map<String, dynamic>? productData;
            if (products is List && products.isNotEmpty) {
              productData = products[0] as Map<String, dynamic>?;
            } else if (products is Map) {
              productData = products as Map<String, dynamic>?;
            }
            
            if (productData != null) {
              if (productData['name'] != null && productLoan['product_name'] == null) {
                productLoan['product_name'] = productData['name'];
              }
              if (productData['image_url'] != null) {
                productLoan['product_image_url'] = productData['image_url'];
              }
            }
          }
          
          // Normalize field names
          if (productLoan['tenure_months'] == null && productLoan['tenure'] != null) {
            productLoan['tenure_months'] = productLoan['tenure'];
          }
          if (productLoan['product_name'] == null) {
            productLoan['product_name'] = 'Product Loan';
          }
          productLoan['loan_type'] = 'product';
          return productLoan;
        }
      } catch (e) {
        debugPrint('⚠️ Loan not found in product_loans table: $e');
      }
      
      return null;
    } catch (e) {
      debugPrint('❌ Error fetching loan application by ID: $e');
      return null;
    }
  }

  // Get user loan applications by user ID directly
  // Fetches from both loans table (general loans) and product_loans table (product purchases via finance)
  Future<List<Map<String, dynamic>>> getUserLoanApplicationsById(String userId) async {
    final c = _client;
    if (c == null) return [];
    
    try {
      final List<Map<String, dynamic>> allApplications = [];
      
      // Fetch general loans from loans table
      try {
        final loansRes = await c
            .from('loans')
            .select('*')
            .eq('user_id', userId)
            .order('created_at', ascending: false);
        
        final loans = (loansRes as List).cast<Map<String, dynamic>>();
        debugPrint('📋 Fetched ${loans.length} general loans for user: $userId');
        
        // Normalize field names for display
        for (var loan in loans) {
          final normalizedLoan = Map<String, dynamic>.from(loan);
          // Map tenure to tenure_months for consistency
          if (loan['tenure_months'] != null) {
            normalizedLoan['tenure_months'] = loan['tenure_months'];
          } else if (loan['tenure'] != null) {
            normalizedLoan['tenure_months'] = loan['tenure'];
          }
          // Ensure product_name exists
          if (normalizedLoan['product_name'] == null) {
            normalizedLoan['product_name'] = 'General Loan';
          }
          normalizedLoan['loan_type'] = 'general'; // Mark as general loan (from loans table)
          // General loans should NOT have product_id or product_image_url
          normalizedLoan['product_id'] = null;
          normalizedLoan['product_image_url'] = null;
          allApplications.add(normalizedLoan);
        }
      } catch (e) {
        debugPrint('⚠️ Error fetching from loans table: $e');
      }
      
      // Fetch product loans from product_loans table with product details
      try {
        // Try to join with products table to get product image and name
        final productLoansRes = await c
            .from('product_loans')
            .select('*, products(image_url, name)')
            .eq('user_id', userId)
            .order('created_at', ascending: false);
        
        final productLoans = (productLoansRes as List).cast<Map<String, dynamic>>();
        debugPrint('📦 Fetched ${productLoans.length} product loans for user: $userId');
        
        // Normalize field names for display
        for (var productLoan in productLoans) {
          final normalizedLoan = Map<String, dynamic>.from(productLoan);
          
          // Extract product details from joined products table
          if (productLoan['products'] != null) {
            final products = productLoan['products'];
            // Handle both array and object formats
            Map<String, dynamic>? productData;
            if (products is List && products.isNotEmpty) {
              productData = products[0] as Map<String, dynamic>?;
            } else if (products is Map) {
              productData = products as Map<String, dynamic>?;
            }
            
            if (productData != null) {
              // Use product name from products table if available
              if (productData['name'] != null && normalizedLoan['product_name'] == null) {
                normalizedLoan['product_name'] = productData['name'];
              }
              // Use product image from products table if available
              if (productData['image_url'] != null) {
                normalizedLoan['product_image_url'] = productData['image_url'];
              }
            }
          }
          
          // Map tenure to tenure_months for consistency
          if (productLoan['tenure_months'] != null) {
            normalizedLoan['tenure_months'] = productLoan['tenure_months'];
          } else if (productLoan['tenure'] != null) {
            normalizedLoan['tenure_months'] = productLoan['tenure'];
          }
          
          // Use product_name from product_loans if not set from products table
          if (normalizedLoan['product_name'] == null || normalizedLoan['product_name'] == '') {
            normalizedLoan['product_name'] = productLoan['product_name'] ?? 'Product Loan';
          }
          
          normalizedLoan['loan_type'] = 'product'; // Mark as product loan
          
          // Add product image URL if available (from product_loans or products table)
          if (normalizedLoan['product_image_url'] == null || normalizedLoan['product_image_url'].toString().isEmpty) {
            if (productLoan['product_image_url'] != null && productLoan['product_image_url'].toString().isNotEmpty) {
              normalizedLoan['product_image_url'] = productLoan['product_image_url'];
            }
          }
          
          // Check if we need to fetch product details (for cart checkout with generic names or missing images)
          final needsProductFetch = (normalizedLoan['product_image_url'] == null || 
                                     normalizedLoan['product_image_url'].toString().isEmpty ||
                                     normalizedLoan['product_name'] == null ||
                                     normalizedLoan['product_name'].toString().toLowerCase().contains('cart purchase') ||
                                     normalizedLoan['product_name'].toString().toLowerCase().contains('item from cart') ||
                                     normalizedLoan['product_name'].toString().toLowerCase().contains('1 item'));
          
          // Try to get product_id from multiple sources
          String? productIdToUse = normalizedLoan['product_id']?.toString();
          
          // If product_id is missing but we have a generic name, try to find product by matching loan amount
          if (productIdToUse == null && needsProductFetch) {
            try {
              // Try to find product by matching loan_amount with product_price and merchant_id
              if (productLoan['merchant_id'] != null && productLoan['loan_amount'] != null) {
                final merchantId = productLoan['merchant_id'].toString();
                final loanAmount = (productLoan['loan_amount'] is num) 
                    ? (productLoan['loan_amount'] as num).toDouble()
                    : double.tryParse(productLoan['loan_amount'].toString()) ?? 0.0;
                
                if (loanAmount > 0) {
                  // Try to find product with matching price (within 5% tolerance)
                  final priceTolerance = loanAmount * 0.05;
                  final minPrice = loanAmount - priceTolerance;
                  final maxPrice = loanAmount + priceTolerance;
                  
                  final productsRes = await c
                      .from('products')
                      .select('id, name, image_url, price')
                      .eq('merchant_id', merchantId)
                      .gte('price', minPrice)
                      .lte('price', maxPrice)
                      .order('created_at', ascending: false)
                      .limit(5);
                  
                  if (productsRes != null && productsRes is List && productsRes.isNotEmpty) {
                    // Use the product with closest price match
                    Map<String, dynamic>? closestProduct;
                    double closestDiff = double.infinity;
                    
                    for (var product in productsRes) {
                      final productMap = product as Map<String, dynamic>;
                      final productPrice = (productMap['price'] is num)
                          ? (productMap['price'] as num).toDouble()
                          : double.tryParse(productMap['price'].toString()) ?? 0.0;
                      final diff = (loanAmount - productPrice).abs();
                      
                      if (diff < closestDiff) {
                        closestDiff = diff;
                        closestProduct = productMap;
                      }
                    }
                    
                    if (closestProduct != null) {
                      productIdToUse = closestProduct['id']?.toString();
                      debugPrint('🔍 Found product_id by price match: $productIdToUse (price diff: ₹${closestDiff.toStringAsFixed(2)})');
                    }
                  }
                  
                  // If no price match, fallback to most recent product from merchant
                  if (productIdToUse == null) {
                    final recentProductsRes = await c
                        .from('products')
                        .select('id, name, image_url')
                        .eq('merchant_id', merchantId)
                        .order('created_at', ascending: false)
                        .limit(1)
                        .maybeSingle();
                    
                    if (recentProductsRes != null) {
                      productIdToUse = recentProductsRes['id']?.toString();
                      debugPrint('🔍 Found product_id from most recent merchant product: $productIdToUse');
                    }
                  }
                }
              }
            } catch (e) {
              debugPrint('⚠️ Could not find product_id from merchant/price match: $e');
            }
          }
          
          // If we have a product_id (from loan or found), fetch product details
          if (needsProductFetch && productIdToUse != null) {
            try {
              final productRes = await c
                  .from('products')
                  .select('image_url, name')
                  .eq('id', productIdToUse)
                  .maybeSingle();
              
              if (productRes != null) {
                // Update image URL if missing
                if ((normalizedLoan['product_image_url'] == null || normalizedLoan['product_image_url'].toString().isEmpty) &&
                    productRes['image_url'] != null && productRes['image_url'].toString().isNotEmpty) {
                  normalizedLoan['product_image_url'] = productRes['image_url'];
                  normalizedLoan['product_id'] = productIdToUse; // Also update product_id if it was missing
                  debugPrint('✅ Fetched product image for loan from products table: ${normalizedLoan['product_image_url']}');
                }
                // Update product name if it's generic
                if (productRes['name'] != null && 
                    (normalizedLoan['product_name'] == null || 
                     normalizedLoan['product_name'].toString().toLowerCase().contains('cart purchase') ||
                     normalizedLoan['product_name'].toString().toLowerCase().contains('item from cart') ||
                     normalizedLoan['product_name'].toString().toLowerCase().contains('1 item'))) {
                  final oldProductName = normalizedLoan['product_name']?.toString() ?? 'null';
                  final actualProductName = productRes['name'].toString();
                  normalizedLoan['product_name'] = actualProductName;
                  normalizedLoan['product_id'] = productIdToUse; // Also update product_id if it was missing
                  debugPrint('✅ Updated product name from "$oldProductName" to "$actualProductName"');
                }
              }
            } catch (e) {
              debugPrint('⚠️ Could not fetch product image for loan: $e');
            }
          }
          
          debugPrint('📦 Product Loan Data:');
          debugPrint('  - product_name: ${normalizedLoan['product_name']}');
          debugPrint('  - product_id: ${normalizedLoan['product_id']}');
          debugPrint('  - product_image_url: ${normalizedLoan['product_image_url']}');
          
          allApplications.add(normalizedLoan);
        }
      } catch (e) {
        debugPrint('⚠️ Error fetching from product_loans table: $e');
        // Fallback: Try without join if join fails
        try {
          final productLoansRes = await c
              .from('product_loans')
              .select('*')
              .eq('user_id', userId)
              .order('created_at', ascending: false);
          
          final productLoans = (productLoansRes as List).cast<Map<String, dynamic>>();
          for (var productLoan in productLoans) {
            final normalizedLoan = Map<String, dynamic>.from(productLoan);
            if (productLoan['tenure_months'] != null) {
              normalizedLoan['tenure_months'] = productLoan['tenure_months'];
            } else if (productLoan['tenure'] != null) {
              normalizedLoan['tenure_months'] = productLoan['tenure'];
            }
            if (normalizedLoan['product_name'] == null) {
              normalizedLoan['product_name'] = productLoan['product_name'] ?? 'Product Loan';
            }
            // Update product name if it's generic (like "1 item from cart", "Cart Purchase")
            final currentProductName = normalizedLoan['product_name']?.toString().toLowerCase() ?? '';
            if ((currentProductName.contains('cart purchase') || 
                 currentProductName.contains('item from cart') ||
                 currentProductName.contains('1 item')) && 
                productLoan['product_id'] != null) {
              try {
                final productRes = await c
                    .from('products')
                    .select('name, image_url')
                    .eq('id', productLoan['product_id'])
                    .maybeSingle();
                
                if (productRes != null) {
                  if (productRes['name'] != null) {
                    normalizedLoan['product_name'] = productRes['name'];
                    debugPrint('✅ Fallback: Updated product name to "${productRes['name']}"');
                  }
                  if (productRes['image_url'] != null && 
                      (normalizedLoan['product_image_url'] == null || normalizedLoan['product_image_url'].toString().isEmpty)) {
                    normalizedLoan['product_image_url'] = productRes['image_url'];
                    debugPrint('✅ Fallback: Updated product image to "${productRes['image_url']}"');
                  }
                }
              } catch (e) {
                debugPrint('⚠️ Fallback: Could not fetch product details: $e');
              }
            }
            normalizedLoan['loan_type'] = 'product';
            if (productLoan['product_image_url'] != null && 
                (normalizedLoan['product_image_url'] == null || normalizedLoan['product_image_url'].toString().isEmpty)) {
              normalizedLoan['product_image_url'] = productLoan['product_image_url'];
            }
            allApplications.add(normalizedLoan);
          }
        } catch (e2) {
          debugPrint('⚠️ Fallback fetch also failed: $e2');
        }
      }
      
      // Sort all applications by created_at (most recent first)
      allApplications.sort((a, b) {
        final dateA = a['created_at']?.toString() ?? '';
        final dateB = b['created_at']?.toString() ?? '';
        return dateB.compareTo(dateA); // Descending order
      });
      
      debugPrint('✅ Total ${allApplications.length} loan applications found for user: $userId');
      return allApplications;
    } catch (e) {
      debugPrint('❌ Error fetching user loan applications by ID: $e');
      return [];
    }
  }

  // Admin operations
  Future<List<Map<String, dynamic>>> getAllUsers() async {
    final c = _client;
    if (c == null) return [];
    
    try {
      final res = await c.from('users').select('*').order('created_at', ascending: false);
      return (res as List).cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint('Error fetching all users: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getUsersByRole(String role) async {
    final c = _client;
    if (c == null) return [];
    
    try {
      final res = await c
          .from('users')
          .select('*')
          .eq('role', role)
          .order('created_at', ascending: false);
      return (res as List).cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint('Error fetching users by role: $e');
      return [];
    }
  }

  Future<void> updateUserStatus(String userId, bool isActive) async {
    final c = _client;
    if (c == null) return;
    
    try {
      await c.from('users').update({'is_active': isActive}).eq('id', userId);
    } catch (e) {
      debugPrint('Error updating user status: $e');
      throw Exception('Failed to update user status: $e');
    }
  }

  /// Delete user account completely from all tables
  /// This deletes the user from user_profiles, users, and auth.users
  /// Related data (cart, wishlist, etc.) will be deleted via CASCADE if foreign keys are set up
  Future<void> deleteUserAccount(String userId, String userEmail) async {
    final c = _client;
    if (c == null) {
      throw Exception('Supabase client not available');
    }

    try {
      final normalizedEmail = userEmail.toLowerCase().trim();
      debugPrint('🗑️ Starting account deletion for user: $userId ($normalizedEmail)');

      // Step 0: First, fetch the user to get the correct IDs from both tables
      Map<String, dynamic>? userFromProfiles;
      Map<String, dynamic>? userFromUsers;
      String? userProfilesId;
      String? userProfilesUserId;
      String? usersTableId;

      try {
        // Get user from user_profiles (don't query user_id as it may not exist)
        final profileRes = await c.from('user_profiles').select('id, email').ilike('email', normalizedEmail).limit(1);
        final profileList = (profileRes as List).cast<Map<String, dynamic>>();
        if (profileList.isNotEmpty) {
          userFromProfiles = profileList.first;
          userProfilesId = userFromProfiles['id']?.toString();
          // Try to get user_id if it exists, but don't fail if it doesn't
          try {
            userProfilesUserId = userFromProfiles['user_id']?.toString();
          } catch (_) {
            // user_id column doesn't exist, that's okay
            userProfilesUserId = null;
          }
          debugPrint('📋 Found user in user_profiles:');
          debugPrint('   - user_profiles.id: $userProfilesId');
          if (userProfilesUserId != null) {
            debugPrint('   - user_profiles.user_id: $userProfilesUserId');
          }
          debugPrint('   - email: ${userFromProfiles['email']}');
        }
      } catch (e) {
        debugPrint('⚠️ Error fetching from user_profiles: $e');
      }

      try {
        // Get user from users table
        final usersRes = await c.from('users').select('id, email').ilike('email', normalizedEmail).limit(1);
        final usersList = (usersRes as List).cast<Map<String, dynamic>>();
        if (usersList.isNotEmpty) {
          userFromUsers = usersList.first;
          usersTableId = userFromUsers['id']?.toString();
          debugPrint('📋 Found user in users table:');
          debugPrint('   - users.id: $usersTableId');
          debugPrint('   - email: ${userFromUsers['email']}');
        }
      } catch (e) {
        debugPrint('⚠️ Error fetching from users table: $e');
      }

      // Determine which IDs to use for deletion
      // Priority: use the IDs we found, fallback to the userId parameter
      final idsToTry = <String>{};
      if (userProfilesId != null) idsToTry.add(userProfilesId);
      if (userProfilesUserId != null) idsToTry.add(userProfilesUserId);
      if (usersTableId != null) idsToTry.add(usersTableId);
      if (userId.isNotEmpty) idsToTry.add(userId);

      debugPrint('🔑 IDs to try for deletion: ${idsToTry.toList()}');

      // Step 0.5: Delete related data FIRST to avoid foreign key constraint violations
      // Delete in order: orders (which reference addresses), then addresses, then other data
      debugPrint('🗑️ Step 0.5: Deleting related data first...');
      
      // Delete orders FIRST (they reference addresses via address_id)
      for (final id in idsToTry) {
        try {
          await c.from('orders').delete().eq('user_id', id);
          debugPrint('✅ Deleted orders for user: $id');
        } catch (e) {
          debugPrint('⚠️ Error deleting orders for user $id: $e');
        }
      }

      // Delete cart items
      for (final id in idsToTry) {
        try {
          await c.from('cart').delete().eq('user_id', id);
          debugPrint('✅ Deleted cart items for user: $id');
        } catch (e) {
          debugPrint('⚠️ Error deleting cart items for user $id: $e');
        }
      }

      // Delete wishlist items
      for (final id in idsToTry) {
        try {
          await c.from('wishlist').delete().eq('user_id', id);
          debugPrint('✅ Deleted wishlist items for user: $id');
        } catch (e) {
          debugPrint('⚠️ Error deleting wishlist items for user $id: $e');
        }
      }

      // Delete loan applications
      for (final id in idsToTry) {
        try {
          await c.from('loan_applications').delete().eq('user_id', id);
          debugPrint('✅ Deleted loan applications for user: $id');
        } catch (e) {
          debugPrint('⚠️ Error deleting loan applications for user $id: $e');
        }
      }

      // Delete product loans
      for (final id in idsToTry) {
        try {
          await c.from('product_loans').delete().eq('user_id', id);
          debugPrint('✅ Deleted product loans for user: $id');
        } catch (e) {
          debugPrint('⚠️ Error deleting product loans for user $id: $e');
        }
      }

      // Delete general loans
      for (final id in idsToTry) {
        try {
          await c.from('loans').delete().eq('user_id', id);
          debugPrint('✅ Deleted loans for user: $id');
        } catch (e) {
          debugPrint('⚠️ Error deleting loans for user $id: $e');
        }
      }

      // Delete addresses AFTER orders (orders reference addresses)
      for (final id in idsToTry) {
        try {
          final addressesRes = await c.from('addresses').delete().eq('user_id', id).select();
          final addressesCount = (addressesRes as List).length;
          if (addressesCount > 0) {
            debugPrint('✅ Deleted $addressesCount address(es) for user: $id');
          }
        } catch (e) {
          debugPrint('⚠️ Error deleting addresses for user $id: $e');
        }
      }

      debugPrint('✅ Finished deleting related data');

      // Step 1: Delete from user_profiles table (main user data table)
      // Try multiple methods to ensure deletion and check actual results
      int deletedFromUserProfilesCount = 0;
      
      // Try deleting by all possible IDs
      for (final id in idsToTry) {
        try {
          final res = await c.from('user_profiles').delete().eq('id', id).select();
          final count = (res as List).length;
          if (count > 0) {
            debugPrint('✅ Deleted $count row(s) from user_profiles by id: $id');
            deletedFromUserProfilesCount += count;
          }
        } catch (e) {
          debugPrint('⚠️ Could not delete from user_profiles by id $id: $e');
        }

        // Skip user_id deletion if column doesn't exist
        // Only try if we actually found a user_id value
        if (userProfilesUserId != null && userProfilesUserId == id) {
          try {
            final res = await c.from('user_profiles').delete().eq('user_id', id).select();
            final count = (res as List).length;
            if (count > 0) {
              debugPrint('✅ Deleted $count row(s) from user_profiles by user_id: $id');
              deletedFromUserProfilesCount += count;
            }
          } catch (e) {
            // Column might not exist, that's okay
            if (e.toString().contains('does not exist')) {
              debugPrint('⚠️ user_profiles.user_id column does not exist, skipping');
            } else {
              debugPrint('⚠️ Could not delete from user_profiles by user_id $id: $e');
            }
          }
        }
      }

      // Always try by email as well (most reliable)
      try {
        final res3 = await c.from('user_profiles').delete().ilike('email', normalizedEmail).select();
        final count3 = (res3 as List).length;
        if (count3 > 0) {
          debugPrint('✅ Deleted $count3 row(s) from user_profiles by email: $normalizedEmail');
          deletedFromUserProfilesCount += count3;
        }
      } catch (e) {
        debugPrint('⚠️ Could not delete from user_profiles by email: $e');
      }

      if (deletedFromUserProfilesCount > 0) {
        debugPrint('✅ Successfully deleted $deletedFromUserProfilesCount row(s) from user_profiles table');
      } else {
        debugPrint('⚠️ No rows deleted from user_profiles - user may not exist in this table');
      }

      // Step 2: Delete from users table
      int deletedFromUsersCount = 0;
      
      // Try deleting by all possible IDs
      for (final id in idsToTry) {
        try {
          final res = await c.from('users').delete().eq('id', id).select();
          final count = (res as List).length;
          if (count > 0) {
            debugPrint('✅ Deleted $count row(s) from users table by id: $id');
            deletedFromUsersCount += count;
          }
        } catch (e) {
          debugPrint('⚠️ Could not delete from users by id $id: $e');
        }
      }

      // Always try by email as well (most reliable)
      if (deletedFromUsersCount == 0) {
        try {
          final res = await c.from('users').delete().ilike('email', normalizedEmail).select();
          final count = (res as List).length;
          if (count > 0) {
            debugPrint('✅ Deleted $count row(s) from users table by email: $normalizedEmail');
            deletedFromUsersCount += count;
          }
        } catch (e2) {
          debugPrint('⚠️ Could not delete from users by email: $e2');
        }
      }

      // Check if we found the user but couldn't delete
      if (deletedFromUsersCount == 0 && deletedFromUserProfilesCount == 0) {
        // If we found the user but couldn't delete, it's likely a permissions/RLS issue
        if (userFromProfiles != null || userFromUsers != null) {
          debugPrint('❌ User was found but deletion failed - likely RLS/permissions issue');
          debugPrint('   User exists in:');
          if (userFromProfiles != null) debugPrint('     - user_profiles table');
          if (userFromUsers != null) debugPrint('     - users table');
          debugPrint('   Possible causes:');
          debugPrint('     1. Row Level Security (RLS) policies blocking deletion');
          debugPrint('     2. User does not have DELETE permission on these tables');
          debugPrint('     3. Foreign key constraints preventing deletion');
          throw Exception('Account deletion failed due to RLS (Row Level Security) policies. To fix this:\n\n1. Open Supabase Dashboard → SQL Editor\n2. Run the SQL script: FIX_ACCOUNT_DELETION_RLS.sql\n3. This will create DELETE policies for user_profiles and users tables\n4. Try deleting your account again\n\nIf the issue persists, contact support.');
        } else {
          // User doesn't exist in either table
          debugPrint('⚠️ User not found in user_profiles or users tables');
          debugPrint('   This might be okay if user only exists in auth.users');
          // Don't throw error - user might only exist in auth.users
        }
      }

      if (deletedFromUsersCount == 0 && deletedFromUserProfilesCount > 0) {
        debugPrint('⚠️ WARNING: No rows deleted from users table, but user_profiles was deleted');
        debugPrint('   User should still be unable to login since user_profiles is the main table');
        // This is not necessarily fatal - user_profiles might be the main table
      }

      if (deletedFromUsersCount > 0 && deletedFromUserProfilesCount == 0) {
        debugPrint('⚠️ WARNING: No rows deleted from user_profiles table, but users was deleted');
        debugPrint('   User should still be unable to login since users table was deleted');
        // This is not necessarily fatal - users table deletion might be sufficient
      }

      // Step 3: Related data was already deleted in Step 0.5
      // (moved earlier to avoid foreign key constraint violations)

      // Step 4: Delete from auth.users (Supabase Auth)
      // This is CRITICAL - without this, user can still login
      // The delete_auth_user function must be created in Supabase SQL Editor
      bool authUserDeleted = false;
      try {
        debugPrint('🗑️ Attempting to delete from auth.users...');
        final result = await c.rpc('delete_auth_user', params: {'user_id': userId});
        if (result == true) {
          authUserDeleted = true;
          debugPrint('✅ Successfully deleted from auth.users');
        } else {
          debugPrint('⚠️ delete_auth_user function returned false - user may not exist in auth.users');
          // Check if user exists in auth.users by trying to get their email
          try {
            final authUser = await c.auth.getUser();
            if (authUser.user != null && authUser.user!.id == userId) {
              debugPrint('❌ User still exists in auth.users - deletion failed!');
              throw Exception('Failed to delete user from auth.users. Please ensure delete_auth_user function is created in Supabase.');
            } else {
              debugPrint('✅ User does not exist in auth.users (may have been deleted already)');
              authUserDeleted = true;
            }
          } catch (e) {
            debugPrint('⚠️ Could not verify auth.users deletion: $e');
            // Assume deletion worked if we can't verify
            authUserDeleted = true;
          }
        }
      } catch (e) {
        debugPrint('❌ Error deleting from auth.users: $e');
        // This is critical - throw error so user knows deletion is incomplete
        throw Exception('Account deletion incomplete: Could not delete from auth.users. '
            'Please ensure DELETE_AUTH_USER_FUNCTION.sql has been run in Supabase SQL Editor. '
            'Error: ${e.toString()}');
      }
      
      if (!authUserDeleted) {
        throw Exception('Account deletion incomplete: User was not deleted from auth.users. '
            'User may still be able to login. Please contact support.');
      }

      // Step 5: Verify deletion by trying to find the user
      // Wait a moment for database to update
      await Future.delayed(const Duration(milliseconds: 500));
      
      // Check both tables directly
      bool userStillExists = false;
      try {
        final checkUserProfiles = await c.from('user_profiles').select('id').ilike('email', normalizedEmail).limit(1);
        if ((checkUserProfiles as List).isNotEmpty) {
          debugPrint('⚠️ User still exists in user_profiles table!');
          userStillExists = true;
        }
      } catch (e) {
        debugPrint('⚠️ Error checking user_profiles: $e');
      }

      try {
        final checkUsers = await c.from('users').select('id').ilike('email', normalizedEmail).limit(1);
        if ((checkUsers as List).isNotEmpty) {
          debugPrint('⚠️ User still exists in users table!');
          userStillExists = true;
        }
      } catch (e) {
        debugPrint('⚠️ Error checking users table: $e');
      }

      // Also use getUserByEmail as final check
      final verifyUser = await getUserByEmail(normalizedEmail);
      if (verifyUser != null) {
        debugPrint('⚠️ getUserByEmail still returns user: ${verifyUser['email']}');
        userStillExists = true;
      }

      if (userStillExists) {
        debugPrint('⚠️ WARNING: User still exists after deletion! Email: $normalizedEmail');
        debugPrint('   This may be due to:');
        debugPrint('   1. Database replication delay');
        debugPrint('   2. User exists in auth.users (which getUserByEmail might check)');
        debugPrint('   3. Caching issues');
        debugPrint('   However, user should not be able to login since user_profiles/users are deleted.');
        // Don't throw error - deletion from main tables succeeded
        // User won't be able to login anyway
      } else {
        debugPrint('✅ Verified: User no longer exists in database');
      }

      debugPrint('✅ Account deletion completed for user: $userId ($normalizedEmail)');
    } catch (e) {
      debugPrint('❌ Error deleting user account: $e');
      throw Exception('Failed to delete account: ${e.toString()}');
    }
  }

  // Merchant details methods
  Future<Map<String, dynamic>?> getMerchantByUserId(String userId) async {
    final c = _client;
    if (c == null) return null;
    
    try {
      final res = await c
          .from('merchants')
          .select('*')
          .eq('user_id', userId)
          .limit(1);
      
      final list = (res as List).cast<Map<String, dynamic>>();
      if (list.isEmpty) {
        return null;
      }
      
      return list.first;
    } catch (e) {
      debugPrint('Error fetching merchant by user ID: $e');
      return null;
    }
  }

  Future<void> createMerchantRecord(String userId, String? name, String? email) async {
    final c = _client;
    if (c == null) return;
    
    try {
      // Create merchant record in merchants table
      await c.from('merchants').insert({
        'user_id': userId,
        'name': name,
        'email': email,
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      });
      
      debugPrint('✅ Merchant record created successfully for user: $userId');
    } catch (e) {
      debugPrint('❌ Error creating merchant record: $e');
      // If RLS blocks the insert, skip creating the merchants row gracefully
      if (e.toString().contains('row-level security') || e.toString().contains('42501')) {
        debugPrint('🔒 RLS prevents inserting into merchants. Skipping merchants row creation.');
        return;
      }
      throw Exception('Failed to create merchant record: $e');
    }
  }

  Future<void> createNbfcAdminRecord(String userId, String? name, String? email) async {
    final c = _client;
    if (c == null) return;
    
    try {
      // Create NBFC admin record in admins table
      await c.from('admins').insert({
        'user_id': userId,
        'name': name,
        'email': email,
        // Keep payload minimal to match varying schemas across environments
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      });
      
      debugPrint('✅ NBFC Admin record created successfully for user: $userId');
    } catch (e) {
      debugPrint('❌ Error creating NBFC admin record: $e');
      throw Exception('Failed to create NBFC admin record: $e');
    }
  }

  /// Fetch NBFC profile data including processing fee GST rate
  /// Returns null if not found or if table doesn't exist
  Future<Map<String, dynamic>?> getNbfcProfile() async {
    final c = _client;
    if (c == null) return null;
    
    try {
      // Try to fetch from nbfc_profiles table if it exists
      try {
        final res = await c.from('nbfc_profiles').select('*').limit(1);
        final profiles = (res as List).cast<Map<String, dynamic>>();
        if (profiles.isNotEmpty) {
          debugPrint('✅ Found NBFC profile');
          return profiles.first;
        }
      } catch (e) {
        debugPrint('⚠️ nbfc_profiles table not found or error: $e');
      }
      
      // Try to fetch from admins table where role is nbfc_admin
      try {
        final res = await c
            .from('admins')
            .select('*')
            .limit(1);
        final admins = (res as List).cast<Map<String, dynamic>>();
        if (admins.isNotEmpty) {
          debugPrint('✅ Found admin record (may contain NBFC settings)');
          return admins.first;
        }
      } catch (e) {
        debugPrint('⚠️ Error fetching from admins table: $e');
      }
      
      return null;
    } catch (e) {
      debugPrint('❌ Error fetching NBFC profile: $e');
      return null;
    }
  }

  /// Validates if a referral code belongs to a specific merchant
  /// Returns true if valid, false otherwise
  Future<bool> validateReferralCode(String referralCode, String merchantId) async {
    final c = _client;
    if (c == null) {
      debugPrint('❌ Supabase client not available for referral code validation');
      return false;
    }
    
    try {
      debugPrint('🔍 Validating referral code: "$referralCode" for merchant: $merchantId');
      
      // Query merchant_profiles to check if referral code matches the merchant
      final result = await c
          .from('merchant_profiles')
          .select('merchant_id, referral_code')
          .eq('merchant_id', merchantId)
          .eq('referral_code', referralCode.trim())
          .maybeSingle();
      
      if (result != null && result['referral_code'] != null) {
        final storedCode = result['referral_code'].toString().trim();
        final inputCode = referralCode.trim();
        
        if (storedCode.toLowerCase() == inputCode.toLowerCase()) {
          debugPrint('✅ Referral code is valid for merchant: $merchantId');
          return true;
        }
      }
      
      debugPrint('❌ Referral code "$referralCode" is not valid for merchant: $merchantId');
      return false;
    } catch (e) {
      debugPrint('❌ Error validating referral code: $e');
      return false;
    }
  }

  Future<Map<String, dynamic>?> getMerchantDetails(String merchantId) async {
    final c = _client;
    if (c == null) return null;
    
    try {
      debugPrint('🔍 Fetching merchant details for merchantId: $merchantId');
      debugPrint('   merchantId type: ${merchantId.runtimeType}');
      
      // products.merchant_id references user_profiles.id
      // merchant_profiles.merchant_id also references user_profiles.id
      // So merchantId from product should be a user_profiles.id
      
      // First, try direct lookup in merchant_profiles
      debugPrint('🔍 Step 1: Querying merchant_profiles with merchant_id: $merchantId');
      try {
        // Try exact match first
        var profileRes = await c
            .from('merchant_profiles')
            .select('*')
            .eq('merchant_id', merchantId)
            .limit(1);
        
        var profileList = (profileRes as List).cast<Map<String, dynamic>>();
        debugPrint('📊 merchant_profiles query (exact match) returned ${profileList.length} records');
        
        // If no exact match, try to see all merchant_profiles to debug
        if (profileList.isEmpty) {
          debugPrint('🔍 No exact match found, checking all merchant_profiles records...');
          try {
            final allProfilesRes = await c
                .from('merchant_profiles')
                .select('merchant_id, owner_name, business_name')
                .limit(20);
            final allProfiles = (allProfilesRes as List).cast<Map<String, dynamic>>();
            debugPrint('📊 Total merchant_profiles in database: ${allProfiles.length}');
            if (allProfiles.isEmpty) {
              debugPrint('⚠️ RLS may be blocking access - check RLS policies on merchant_profiles table');
              debugPrint('   Run FIX_MERCHANT_PROFILES_RLS.sql in Supabase SQL Editor');
            } else {
              for (var profile in allProfiles) {
                debugPrint('   merchant_id: ${profile['merchant_id']} | owner: ${profile['owner_name']} | business: ${profile['business_name']}');
              }
            }
          } catch (e2) {
            debugPrint('⚠️ Could not fetch all merchant_profiles: $e2');
            debugPrint('   This is likely an RLS (Row Level Security) issue');
            debugPrint('   Error details: ${e2.toString()}');
          }
        }
        
        if (profileList.isNotEmpty) {
          final profile = profileList.first;
          debugPrint('✅ Found merchant profile (direct lookup):');
          debugPrint('   owner_name: ${profile['owner_name']}');
          debugPrint('   business_name: ${profile['business_name']}');
          
          // Check if owner_name and business_name are actually populated
          final ownerName = profile['owner_name']?.toString() ?? '';
          final businessName = profile['business_name']?.toString() ?? '';
          
          if (ownerName.isNotEmpty && businessName.isNotEmpty) {
            return {
              'owner_name': ownerName,
              'business_name': businessName,
              'business_type': profile['business_type']?.toString() ?? '',
              'business_category': profile['business_category']?.toString() ?? '',
              'gst_number': profile['gst_number']?.toString() ?? '',
              'pan_number': profile['pan_number']?.toString() ?? '',
              'bank_name': profile['bank_name']?.toString() ?? '',
              'account_number': profile['account_number']?.toString() ?? '',
              'ifsc_code': profile['ifsc_code']?.toString() ?? '',
              'email': profile['email']?.toString() ?? '',
              'phone': profile['phone']?.toString() ?? '',
              'address': profile['address']?.toString() ?? '',
              'website_url': profile['website_url']?.toString() ?? '',
              'subscription': profile['subscription']?.toString() ?? '',
              'interest_rate': profile['interest_rate'],
              'nbfc_id': profile['nbfc_id']?.toString(),
            };
          } else {
            debugPrint('⚠️ merchant_profiles record exists but owner_name or business_name is empty');
            debugPrint('   owner_name: "$ownerName"');
            debugPrint('   business_name: "$businessName"');
          }
        }
      } catch (e) {
        debugPrint('⚠️ Error in direct merchant_profiles lookup: $e');
        debugPrint('   Error details: ${e.toString()}');
      }
      
      // Second, check if merchantId is a user_profiles.id and try to find it
      debugPrint('🔍 Step 2: Checking if merchantId is a user_profiles.id...');
      try {
        final userProfileRes = await c
            .from('user_profiles')
            .select('id, email, full_name')
            .eq('id', merchantId)
            .limit(1);
        
        final userProfileList = (userProfileRes as List).cast<Map<String, dynamic>>();
        if (userProfileList.isNotEmpty) {
          final userProfile = userProfileList.first;
          final userEmail = userProfile['email']?.toString() ?? '';
          debugPrint('✅ merchantId is a valid user_profiles.id');
          debugPrint('   User: ${userProfile['full_name']} (${userEmail})');
          
          // Try to find merchant_profiles by email as alternative lookup
          if (userEmail.isNotEmpty) {
            debugPrint('🔍 Step 2a: Trying to find merchant_profiles by email: $userEmail');
            try {
              final profileResByEmail = await c
                  .from('merchant_profiles')
                  .select('*')
                  .eq('email', userEmail)
                  .limit(1);
              
              final profileListByEmail = (profileResByEmail as List).cast<Map<String, dynamic>>();
              if (profileListByEmail.isNotEmpty) {
                final profile = profileListByEmail.first;
                debugPrint('✅ Found merchant profile by email lookup:');
                debugPrint('   merchant_id in profile: ${profile['merchant_id']}');
                debugPrint('   owner_name: ${profile['owner_name']}');
                debugPrint('   business_name: ${profile['business_name']}');
                
                final ownerName = profile['owner_name']?.toString() ?? '';
                final businessName = profile['business_name']?.toString() ?? '';
                
                if (ownerName.isNotEmpty && businessName.isNotEmpty) {
                  return {
                    'owner_name': ownerName,
                    'business_name': businessName,
                    'business_type': profile['business_type']?.toString() ?? '',
                    'business_category': profile['business_category']?.toString() ?? '',
                    'gst_number': profile['gst_number']?.toString() ?? '',
                    'pan_number': profile['pan_number']?.toString() ?? '',
                    'bank_name': profile['bank_name']?.toString() ?? '',
                    'account_number': profile['account_number']?.toString() ?? '',
                    'ifsc_code': profile['ifsc_code']?.toString() ?? '',
                    'email': profile['email']?.toString() ?? '',
                    'phone': profile['phone']?.toString() ?? '',
                    'address': profile['address']?.toString() ?? '',
                    'website_url': profile['website_url']?.toString() ?? '',
                  };
                }
              }
            } catch (e) {
              debugPrint('⚠️ Error looking up merchant_profiles by email: $e');
            }
          }
          
          // Now try to find merchant_profiles with this user_profiles.id
          final profileRes2 = await c
              .from('merchant_profiles')
              .select('*')
              .eq('merchant_id', merchantId)
              .limit(1);
          
          final profileList2 = (profileRes2 as List).cast<Map<String, dynamic>>();
          if (profileList2.isNotEmpty) {
            final profile = profileList2.first;
            debugPrint('✅ Found merchant profile via user_profiles.id:');
            debugPrint('   owner_name: ${profile['owner_name']}');
            debugPrint('   business_name: ${profile['business_name']}');
            
            final ownerName = profile['owner_name']?.toString() ?? '';
            final businessName = profile['business_name']?.toString() ?? '';
            
            if (ownerName.isNotEmpty && businessName.isNotEmpty) {
              return {
                'owner_name': ownerName,
                'business_name': businessName,
                'business_type': profile['business_type']?.toString() ?? '',
                'business_category': profile['business_category']?.toString() ?? '',
                'gst_number': profile['gst_number']?.toString() ?? '',
                'pan_number': profile['pan_number']?.toString() ?? '',
                'bank_name': profile['bank_name']?.toString() ?? '',
                'account_number': profile['account_number']?.toString() ?? '',
                'ifsc_code': profile['ifsc_code']?.toString() ?? '',
                'email': profile['email']?.toString() ?? '',
                'phone': profile['phone']?.toString() ?? '',
                'address': profile['address']?.toString() ?? '',
                'website_url': profile['website_url']?.toString() ?? '',
                'interest_rate': profile['interest_rate'],
                'nbfc_id': profile['nbfc_id']?.toString(),
              };
            } else {
              debugPrint('⚠️ merchant_profiles record exists but owner_name or business_name is empty');
            }
          } else {
            debugPrint('⚠️ No merchant_profiles record found for user_profiles.id: $merchantId');
            debugPrint('   This merchant may not have completed their profile setup');
          }
        }
      } catch (e) {
        debugPrint('⚠️ Error checking user_profiles: $e');
      }
      
      // Third, try to find user_profiles.id from users.user_id
      debugPrint('🔍 Step 3: Checking if merchantId is a users.user_id...');
      try {
        final userProfileRes = await c
            .from('user_profiles')
            .select('id')
            .eq('user_id', merchantId)
            .limit(1);
        
        final userProfileList = (userProfileRes as List).cast<Map<String, dynamic>>();
        if (userProfileList.isNotEmpty) {
          final userProfileId = userProfileList.first['id']?.toString();
          if (userProfileId != null && userProfileId.isNotEmpty) {
            debugPrint('✅ Found user_profiles.id: $userProfileId from users.user_id: $merchantId');
            
            // Now query merchant_profiles with the user_profiles.id
            final profileRes2 = await c
                .from('merchant_profiles')
                .select('*')
                .eq('merchant_id', userProfileId)
                .limit(1);
            
            final profileList2 = (profileRes2 as List).cast<Map<String, dynamic>>();
            if (profileList2.isNotEmpty) {
              final profile = profileList2.first;
              debugPrint('✅ Found merchant profile via users.user_id lookup:');
              debugPrint('   owner_name: ${profile['owner_name']}');
              debugPrint('   business_name: ${profile['business_name']}');
              
              return {
                'owner_name': profile['owner_name']?.toString() ?? '',
                'business_name': profile['business_name']?.toString() ?? '',
                'business_type': profile['business_type']?.toString() ?? '',
                'business_category': profile['business_category']?.toString() ?? '',
                'gst_number': profile['gst_number']?.toString() ?? '',
                'pan_number': profile['pan_number']?.toString() ?? '',
                'bank_name': profile['bank_name']?.toString() ?? '',
                'account_number': profile['account_number']?.toString() ?? '',
                'ifsc_code': profile['ifsc_code']?.toString() ?? '',
                'email': profile['email']?.toString() ?? '',
                'phone': profile['phone']?.toString() ?? '',
                'address': profile['address']?.toString() ?? '',
                'website_url': profile['website_url']?.toString() ?? '',
                'interest_rate': profile['interest_rate'],
                'nbfc_id': profile['nbfc_id']?.toString(),
              };
            }
          }
        }
      } catch (e) {
        debugPrint('⚠️ Error looking up user_profiles from users.user_id: $e');
      }
      
      debugPrint('❌ No merchant profile found for merchantId: $merchantId');
      debugPrint('   Tried:');
      debugPrint('   1. Direct merchant_profiles lookup');
      debugPrint('   2. user_profiles.id lookup');
      debugPrint('   3. users.user_id -> user_profiles.id lookup');
      
      // Fallback: Try to get owner_name and business_name from user_profiles table
      // Since merchantId is a user_profiles.id, we can get the user's name as owner_name
      debugPrint('🔍 Step 4: Trying to get data from user_profiles as fallback...');
      try {
        final userProfileRes = await c
            .from('user_profiles')
            .select('id, email, full_name')
            .eq('id', merchantId)
            .limit(1);
        
        final userProfileList = (userProfileRes as List).cast<Map<String, dynamic>>();
        if (userProfileList.isNotEmpty) {
          final userProfile = userProfileList.first;
          final userName = userProfile['full_name']?.toString() ?? '';
          final userEmail = userProfile['email']?.toString() ?? '';
          
          debugPrint('✅ Found user_profiles data:');
          debugPrint('   full_name: $userName');
          debugPrint('   email: $userEmail');
          
          // Use user_profiles.full_name as owner_name if available
          // This is a temporary fallback until merchant creates merchant_profiles record
          debugPrint('⚠️ No merchant_profiles record found, using user_profiles data as fallback');
          debugPrint('   Merchant should create a merchant_profiles record with owner_name and business_name');
          
          // Use full_name if available, otherwise use email prefix
          final ownerName = userName.isNotEmpty ? userName : '';
          final businessName = userName.isNotEmpty ? '$userName Business' : '';
          
          return {
            'owner_name': ownerName, // Use full_name if available
            'business_name': businessName, // Generate business name from owner name
            'business_type': '',
            'business_category': '',
            'gst_number': '',
            'pan_number': '',
            'bank_name': '',
            'account_number': '',
            'ifsc_code': '',
            'email': userEmail,
            'phone': '',
            'address': '',
            'website_url': '',
          };
        }
      } catch (e) {
        debugPrint('⚠️ Error getting user_profiles data: $e');
      }
      
      // Final fallback: Return empty but valid structure
      debugPrint('⚠️ No data found in any table, returning empty structure');
      return {
        'owner_name': '',
        'business_name': '',
        'business_type': '',
        'business_category': '',
        'gst_number': '',
        'pan_number': '',
        'bank_name': '',
        'account_number': '',
        'ifsc_code': '',
        'email': '',
        'phone': '',
        'address': '',
        'website_url': '',
      };
    } catch (e) {
      debugPrint('Error fetching merchant details: $e');
      return {
        'owner_name': '',
        'business_name': '',
        'business_type': '',
        'business_addr': '',
        'gst_number': '',
        'business_pan': '',
        'bank_name': '',
        'account_numl': '',
        'ifsc_code': '',
        'website_url': '',
        'email': '',
        'name': '',
        'interest_rate': null,
        'nbfc_id': null,
      };
    }
  }

  /// Get NBFC Interest Rate for a merchant
  /// Priorities:
  /// 1. Direct override in merchant_profiles (interest_rate)
  /// 2. Rate from linked NBFC via nbfc_id
  /// 3. Returns null if neither is found (Caller should use default)
  Future<double?> getNbfcInterestRate(String merchantId) async {
    final c = _client;
    if (c == null) return null;

    try {
      debugPrint('🔍 Fetching dynamic interest rate for merchant: $merchantId');
      
      // 1. Get merchant details to check for override or NBFC link
      final merchantDetails = await getMerchantDetails(merchantId);
      if (merchantDetails == null) return null;

      // Check for Merchant Override
      if (merchantDetails['interest_rate'] != null) {
         final rate = merchantDetails['interest_rate'];
         debugPrint('✅ Found Merchant Override Interest Rate: $rate');
         return (rate is num) ? rate.toDouble() : double.tryParse(rate.toString());
      }

      // Check for Linked NBFC
      final nbfcId = merchantDetails['nbfc_id'];
      if (nbfcId != null && nbfcId.isNotEmpty) {
        debugPrint('🔍 Merchant is linked to NBFC: $nbfcId. Fetching NBFC rate...');
        
        // Fetch from nbfc_profiles
        try {
          final nbfcRes = await c
              .from('nbfc_profiles')
              .select('interest_rate')
              .eq('nbfc_id', nbfcId)
              .maybeSingle();
          
          if (nbfcRes != null && nbfcRes['interest_rate'] != null) {
            final rate = nbfcRes['interest_rate'];
            debugPrint('✅ Found NBFC Interest Rate: $rate');
             return (rate is num) ? rate.toDouble() : double.tryParse(rate.toString());
          }
        } catch (e) {
          debugPrint('⚠️ Error fetching NBFC profile for rate: $e');
        }
        
        // Fallback: Check nbfc_merchant_mapping if needed (optional based on schema)
      } else {
        debugPrint('ℹ️ No NBFC linked to this merchant');
      }

      return null; 
    } catch (e) {
      debugPrint('❌ Error getting NBFC interest rate: $e');
      return null;
    }
  }

  Future<void> updateMerchantDetails(
    String merchantId, {
    required String shopName,
    required String businessType,
    required String businessAddress,
    required String gstNumber,
    required String panNumber,
    required String bankName,
    required String accountNumber,
    required String ifscCode,
    required String websiteUrl,
    required String email,
    required String name,
  }) async {
    final c = _client;
    if (c == null) {
      throw Exception('Supabase client not configured');
    }
    
    try {
      debugPrint('=== UPDATING MERCHANT DETAILS ===');
      debugPrint('Merchant ID: $merchantId');
      debugPrint('Shop Name: $shopName');
      debugPrint('Business Type: $businessType');
      
      // Check if merchant record exists
      final existingRes = await c
          .from('merchants')
          .select('id')
          .eq('user_id', merchantId)
          .limit(1);
      
      final existingList = (existingRes as List).cast<Map<String, dynamic>>();
      
      if (existingList.isEmpty) {
        // Create new merchant record with only existing columns
        debugPrint('Creating new merchant record...');
        final insertData = {
          'user_id': merchantId,
          'created_at': DateTime.now().toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
        };
        
        // Add columns only if they exist (safe approach)
        if (shopName.isNotEmpty) insertData['business_nam'] = shopName;
        if (businessType.isNotEmpty) insertData['business_type'] = businessType;
        if (businessAddress.isNotEmpty) insertData['business_addr'] = businessAddress;
        if (gstNumber.isNotEmpty) insertData['gst_number'] = gstNumber;
        if (panNumber.isNotEmpty) insertData['business_pan'] = panNumber;
        if (bankName.isNotEmpty) insertData['bank_name'] = bankName;
        if (accountNumber.isNotEmpty) insertData['account_numl'] = accountNumber;
        if (ifscCode.isNotEmpty) insertData['ifsc_code'] = ifscCode;
        if (websiteUrl.isNotEmpty) insertData['website_url'] = websiteUrl;
        if (email.isNotEmpty) insertData['email'] = email;
        if (name.isNotEmpty) insertData['name'] = name;
        
        await c.from('merchants').insert(insertData);
        debugPrint('✅ New merchant record created successfully');
      } else {
        // Update existing merchant record with only existing columns
        debugPrint('Updating existing merchant record...');
        final updateData = {
          'updated_at': DateTime.now().toIso8601String(),
        };
        
        // Add columns only if they exist (safe approach)
        if (shopName.isNotEmpty) updateData['business_nam'] = shopName;
        if (businessType.isNotEmpty) updateData['business_type'] = businessType;
        if (businessAddress.isNotEmpty) updateData['business_addr'] = businessAddress;
        if (gstNumber.isNotEmpty) updateData['gst_number'] = gstNumber;
        if (panNumber.isNotEmpty) updateData['business_pan'] = panNumber;
        if (bankName.isNotEmpty) updateData['bank_name'] = bankName;
        if (accountNumber.isNotEmpty) updateData['account_numl'] = accountNumber;
        if (ifscCode.isNotEmpty) updateData['ifsc_code'] = ifscCode;
        if (websiteUrl.isNotEmpty) updateData['website_url'] = websiteUrl;
        if (email.isNotEmpty) updateData['email'] = email;
        if (name.isNotEmpty) updateData['name'] = name;
        
        await c
            .from('merchants')
            .update(updateData)
            .eq('user_id', merchantId);
        debugPrint('✅ Merchant record updated successfully');
      }
      
      debugPrint('Merchant details updated successfully for user: $merchantId');
    } catch (e) {
      debugPrint('❌ Error updating merchant details: $e');
      
      // Provide specific error messages
      if (e.toString().contains('business_pan') || e.toString().contains('PGRST204')) {
        throw Exception('Database column error: The merchants table is missing required columns. Please check your database schema.');
      } else if (e.toString().contains('row-level security') || e.toString().contains('42501')) {
        throw Exception('Permission error: Please check your database permissions and RLS policies.');
      } else {
        throw Exception('Failed to update merchant details: $e');
      }
    }
  }

  // Add product to Supabase
  Future<void> addProduct(Map<String, dynamic> productData) async {
    final c = _client;
    if (c == null) {
      debugPrint('Supabase client is null, cannot add product');
      return;
    }
    
    try {
      await c.from('products').insert(productData);
      debugPrint('✅ Product added successfully to Supabase!');
    } catch (e) {
      debugPrint('Error adding product to Supabase: $e');
      rethrow;
    }
  }

  // Submit loan application to Supabase
  Future<void> submitLoanApplication(Map<String, dynamic> applicationData) async {
    final c = _client;
    if (c == null) {
      throw Exception('Supabase client not available');
    }

    try {
      debugPrint('Submitting loan application: $applicationData');
      
      // Extract document URLs before inserting loan
      final aadhaarDocUrl = applicationData['aadhaar_document_url'];
      final panDocUrl = applicationData['pan_document_url'];
      final salarySlipDocUrl = applicationData['salary_slip_document_url'];
      final bankStatementDocUrl = applicationData['bank_statement_document_url'];
      final passportPhotoUrl = applicationData['passport_photo_url'];
      
      // DEBUG: Log all document URLs received
      debugPrint('📋 Document URLs received in submitLoanApplication:');
      debugPrint('   aadhaar_document_url: ${aadhaarDocUrl != null && aadhaarDocUrl.toString().isNotEmpty ? "PRESENT (${aadhaarDocUrl.toString().substring(0, 50)}...)" : "MISSING or EMPTY"}');
      debugPrint('   pan_document_url: ${panDocUrl != null && panDocUrl.toString().isNotEmpty ? "PRESENT (${panDocUrl.toString().substring(0, 50)}...)" : "MISSING or EMPTY"}');
      debugPrint('   salary_slip_document_url: ${salarySlipDocUrl != null && salarySlipDocUrl.toString().isNotEmpty ? "PRESENT (${salarySlipDocUrl.toString().substring(0, 50)}...)" : "MISSING or EMPTY"}');
      debugPrint('   bank_statement_document_url: ${bankStatementDocUrl != null && bankStatementDocUrl.toString().isNotEmpty ? "PRESENT (${bankStatementDocUrl.toString().substring(0, 50)}...)" : "MISSING or EMPTY"}');
      debugPrint('   passport_photo_url: ${passportPhotoUrl != null && passportPhotoUrl.toString().isNotEmpty ? "PRESENT (${passportPhotoUrl.toString().substring(0, 50)}...)" : "MISSING or EMPTY"}');
      
      // Insert into loans table WITHOUT document URLs
      // Build loanData map, mapping to the actual schema (first_name, last_name, email_id, etc.)
      final loanData = <String, dynamic>{};
      
      // Handle user_id - convert to UUID format if needed
      if (applicationData['user_id'] != null) {
        loanData['user_id'] = applicationData['user_id'];
      }
      
      // Split name into first_name and last_name (required NOT NULL fields)
      final fullName = (applicationData['applicant_name'] ?? applicationData['full_name'] ?? '').toString().trim();
      if (fullName.isNotEmpty) {
        final nameParts = fullName.split(' ');
        loanData['first_name'] = nameParts[0]; // First part is first name
        loanData['last_name'] = nameParts.length > 1 
            ? nameParts.sublist(1).join(' ')  // Rest is last name
            : ''; // If no space, use empty string for last_name
      } else {
        // If no name provided, use defaults to satisfy NOT NULL constraint
        loanData['first_name'] = applicationData['applicant_name'] ?? 'N/A';
        loanData['last_name'] = '';
      }
      
      // Map email to email_id (required NOT NULL)
      if ((applicationData['applicant_email'] ?? applicationData['email']) != null) {
        loanData['email_id'] = applicationData['applicant_email'] ?? applicationData['email'];
      } else {
        loanData['email_id'] = applicationData['applicant_email'] ?? applicationData['email'] ?? 'noemail@example.com';
      }
      
      // Map phone to mobile_primary (required NOT NULL)
      if ((applicationData['applicant_phone'] ?? applicationData['phone']) != null) {
        loanData['mobile_primary'] = applicationData['applicant_phone'] ?? applicationData['phone'];
      } else {
        loanData['mobile_primary'] = applicationData['applicant_phone'] ?? applicationData['phone'] ?? '0000000000';
      }
      
      // Map alternative phone to mobile_alternative (optional)
      if (applicationData['alternative_phone'] != null) {
        loanData['mobile_alternative'] = applicationData['alternative_phone'];
      }
      
      // Map address (required NOT NULL)
      final address = (applicationData['applicant_address'] ?? applicationData['address'] ?? '').toString().trim();
      if (address.isNotEmpty) {
        loanData['address'] = address;
      } else {
        loanData['address'] = 'Not provided';
      }
      
      // Map pincode to pin_code (required NOT NULL)
      if (applicationData['pincode'] != null) {
        loanData['pin_code'] = applicationData['pincode'];
      } else {
        loanData['pin_code'] = '000000';
      }
      // Required NOT NULL fields with defaults if missing
      // Date of birth (required NOT NULL)
      if (applicationData['date_of_birth'] != null) {
        try {
          final dob = DateTime.parse(applicationData['date_of_birth']);
          loanData['date_of_birth'] = dob.toIso8601String().split('T')[0]; // Format as YYYY-MM-DD
        } catch (e) {
          loanData['date_of_birth'] = '2000-01-01'; // Default date
        }
      } else {
        loanData['date_of_birth'] = '2000-01-01'; // Default date
      }
      
      // Father/Mother/Spouse name (required NOT NULL)
      loanData['father_mother_spouse_name'] = applicationData['father_mother_spouse_name'] ?? 
                                              applicationData['father_name'] ?? 
                                              applicationData['mother_name'] ?? 
                                              'Not provided';
      
      // Aadhaar number (required NOT NULL)
      if (applicationData['aadhaar_number'] != null && applicationData['aadhaar_number'].toString().isNotEmpty) {
        loanData['aadhaar_number'] = applicationData['aadhaar_number'];
      } else {
        loanData['aadhaar_number'] = '000000000000';
      }
      
      // PAN number (required NOT NULL)
      if (applicationData['pan_number'] != null && applicationData['pan_number'].toString().isNotEmpty) {
        loanData['pan_number'] = applicationData['pan_number'];
      } else {
        loanData['pan_number'] = 'NOPAN0000N';
      }
      
      // Gender (required NOT NULL)
      loanData['gender'] = applicationData['gender'] ?? 'Male';
      
      // Marital status (required NOT NULL)
      loanData['marital_status'] = applicationData['marital_status'] ?? 'Single';
      
      // Occupation (required NOT NULL)
      if (applicationData['occupation'] != null && applicationData['occupation'].toString().isNotEmpty) {
        loanData['occupation'] = applicationData['occupation'];
      } else {
        loanData['occupation'] = 'Not specified';
      }
      
      // Loan amount (required NOT NULL) - ensure it's rounded to integer (no decimals)
      final loanAmountRaw = applicationData['loan_amount'] ?? 0;
      final loanAmount = (loanAmountRaw is num) ? loanAmountRaw.round() : (double.tryParse(loanAmountRaw.toString())?.round() ?? 0);
      loanData['loan_amount'] = loanAmount;
      
      // Tenure (required NOT NULL)
      loanData['tenure'] = applicationData['tenure_months'] ?? 12;
      
      // Processing fee (required NOT NULL)
      loanData['processing_fee'] = applicationData['processing_fee'] ?? 0;
      
      // Status (required NOT NULL)
      loanData['status'] = applicationData['status'] ?? 'Pending';
      
      // Declaration accepted (required NOT NULL)
      loanData['declaration_accepted'] = applicationData['declaration_accepted'] ?? false;
      
      // Optional fields
      if (applicationData['monthly_income'] != null) loanData['monthly_income'] = applicationData['monthly_income'];
      if (applicationData['employment_type'] != null) loanData['employment_type'] = applicationData['employment_type'];
      if (applicationData['loan_purpose'] != null) loanData['loan_purpose'] = applicationData['loan_purpose'];
      
      // Referral code (pass through to loanData so it's available in _saveProductLoanOnly)
      if (applicationData['referral_code'] != null && applicationData['referral_code'].toString().isNotEmpty) {
        loanData['referral_code'] = applicationData['referral_code'].toString().trim();
        debugPrint('📋 Passing referral_code to loanData: ${loanData['referral_code']}');
      }
      if (applicationData['who_referred'] != null || applicationData['merchant_id'] != null) {
        loanData['introduced_by'] = applicationData['who_referred'] ?? applicationData['merchant_id'];
      }
      
      // Reference fields (required NOT NULL) - use defaults
      loanData['reference1_name'] = applicationData['reference1_name'] ?? 'Not provided';
      loanData['reference1_address'] = applicationData['reference1_address'] ?? 'Not provided';
      loanData['reference1_contact'] = applicationData['reference1_contact'] ?? '0000000000';
      loanData['reference1_relationship'] = applicationData['reference1_relationship'] ?? 'Friend';
      
      loanData['reference2_name'] = applicationData['reference2_name'] ?? 'Not provided';
      loanData['reference2_address'] = applicationData['reference2_address'] ?? 'Not provided';
      loanData['reference2_contact'] = applicationData['reference2_contact'] ?? '0000000000';
      loanData['reference2_relationship'] = applicationData['reference2_relationship'] ?? 'Friend';
      
      // Interest scheme (required NOT NULL)
      loanData['interest_scheme'] = applicationData['interest_scheme'] ?? 'Standard';
      
      // Interest rate (from EMI plan, fetched from product table)
      if (applicationData['interest_rate'] != null) {
        loanData['interest_rate'] = applicationData['interest_rate'];
      }
      
      // Gold price lock date (required NOT NULL)
      loanData['gold_price_lock_date'] = DateTime.now().toIso8601String().split('T')[0];
      
      // Bank details (optional but we map them)
      if (applicationData['bank_name'] != null) loanData['bank_name'] = applicationData['bank_name'];
      if (applicationData['account_number'] != null) loanData['account_number'] = applicationData['account_number'];
      if (applicationData['ifsc_code'] != null) loanData['ifsc_code'] = applicationData['ifsc_code'];
      
      // Metadata
      if (applicationData['product_name'] != null) loanData['product_name'] = applicationData['product_name'];
      if (applicationData['created_at'] != null) loanData['created_at'] = applicationData['created_at'];
      
      // Check if this is a product purchase via finance (including cart checkout)
      final isProductPurchase = applicationData['isProductPurchase'] == true;
      final isCartCheckout = applicationData['isCartCheckout'] == true;
      
      String? loanId;
      
      if (isProductPurchase || isCartCheckout) {
        // Product purchase via finance (single product or cart checkout): Save ONLY to product_loans table
        if (isCartCheckout) {
          debugPrint('🛒 Cart checkout detected - saving to product_loans table as product purchase');
        } else {
          debugPrint('📦 Product purchase detected - saving to product_loans table only');
        }
        loanId = await _saveProductLoanOnly(applicationData, loanData);
        
        if (loanId == null) {
          throw Exception('Failed to create product loan - no response from database');
        }
        
        debugPrint('✅ Product loan created successfully with ID: $loanId');
      } else {
        // General loan application: Save ONLY to loans table
        debugPrint('💼 General loan application - saving to loans table only');
        debugPrint('Inserting loan data: $loanData');
        
        // Ensure required fields for loans table (simpler schema)
        // Map detailed fields to simple fields if needed
        if (loanData['name'] == null && loanData['first_name'] != null) {
          final firstName = loanData['first_name'] ?? '';
          final lastName = loanData['last_name'] ?? '';
          loanData['name'] = '$firstName $lastName'.trim();
        }
        if (loanData['email'] == null && loanData['email_id'] != null) {
          loanData['email'] = loanData['email_id'];
        }
        if (loanData['phone'] == null && loanData['mobile_primary'] != null) {
          loanData['phone'] = loanData['mobile_primary'];
        }
        if (loanData['tenure_months'] == null && loanData['tenure'] != null) {
          loanData['tenure_months'] = loanData['tenure'];
        }
        // Note: pin_code is already correctly mapped earlier (line 1964), no need to add pincode
        // Remove pincode if it exists (database column is pin_code, not pincode)
        loanData.remove('pincode');
        
        // Ensure loan_amount is set
        if (loanData['loan_amount'] == null || loanData['loan_amount'] == 0) {
          loanData['loan_amount'] = applicationData['loan_amount'] ?? 0;
        }
        
        debugPrint('📋 Final loan data to insert: ${loanData.keys.toList()}');
        
        // Debug: Check authentication status before insert
        final currentUser = c.auth.currentUser;
        final session = c.auth.currentSession;
        debugPrint('🔐 Authentication status before insert:');
        debugPrint('   User ID: ${currentUser?.id ?? "NOT AUTHENTICATED"}');
        debugPrint('   Session: ${session != null ? "ACTIVE" : "NO SESSION"}');
        debugPrint('   Role: ${currentUser != null ? "authenticated" : "anon"}');
        debugPrint('   user_id in loanData: ${loanData['user_id']}');
        
        final response = await c.from('loans').insert(loanData).select();
        
        if (response == null || response.isEmpty) {
          throw Exception('Failed to create loan - no response from database');
        }
        
        loanId = response[0]['id'] as String?;
        if (loanId == null) {
          throw Exception('Failed to get loan ID from response');
        }
        
        debugPrint('✅ Loan created successfully with ID: $loanId');
        debugPrint('📝 Loan details stored in loans table');
      }
      
      // Insert documents into loan_documents table (works for both loans and product_loans)
      // Documents are already uploaded to Supabase Storage, now we store the URLs
      final List<Map<String, dynamic>> documentsToInsert = [];
      
      // Determine loan_type based on which table the loan was saved to
      final loanType = isProductPurchase ? 'product' : 'general';
      
      debugPrint('📄 Preparing to save documents to loan_documents table');
      debugPrint('   Loan ID: $loanId');
      debugPrint('   Loan Type: $loanType');
      
      // Validate loanId before adding documents
      if (loanId == null || loanId.toString().isEmpty) {
        throw Exception('Loan ID is required to save documents. Loan was not created successfully.');
      }
      
      debugPrint('📋 Preparing to save documents with loan_id: $loanId');
      debugPrint('   Loan type: $loanType');
      debugPrint('   All documents will be linked to the SAME loan_id: $loanId');
      
      // Check each document URL and add to insert list
      if (aadhaarDocUrl != null && aadhaarDocUrl.toString().isNotEmpty) {
        final fileName = _extractFileNameFromUrl(aadhaarDocUrl.toString()) ?? 'aadhaar_document';
        documentsToInsert.add({
          'loan_id': loanId.toString(),  // Ensure it's a string
          'loan_type': loanType,
          'document_type': 'aadhaar',
          'file_name': fileName,
          'file_path': aadhaarDocUrl.toString(),
        });
        debugPrint('   ✅ Aadhaar document added - loan_id: $loanId, file_path length: ${aadhaarDocUrl.toString().length}');
      } else {
        debugPrint('   ⚠️ Aadhaar document URL is NULL or EMPTY - will not be saved');
      }
      
      if (panDocUrl != null && panDocUrl.toString().isNotEmpty) {
        final fileName = _extractFileNameFromUrl(panDocUrl.toString()) ?? 'pan_document';
        documentsToInsert.add({
          'loan_id': loanId.toString(),  // Ensure it's a string
          'loan_type': loanType,
          'document_type': 'pan',
          'file_name': fileName,
          'file_path': panDocUrl.toString(),
        });
        debugPrint('   ✅ PAN document added - loan_id: $loanId, file_path length: ${panDocUrl.toString().length}');
      } else {
        debugPrint('   ⚠️ PAN document URL is NULL or EMPTY - will not be saved');
      }
      
      if (salarySlipDocUrl != null && salarySlipDocUrl.toString().isNotEmpty) {
        final fileName = _extractFileNameFromUrl(salarySlipDocUrl.toString()) ?? 'salary_slip';
        documentsToInsert.add({
          'loan_id': loanId.toString(),  // Ensure it's a string
          'loan_type': loanType,
          'document_type': 'salary_slip',
          'file_name': fileName,
          'file_path': salarySlipDocUrl.toString(),
        });
        debugPrint('   ✅ Salary Slip document added - loan_id: $loanId, file_path length: ${salarySlipDocUrl.toString().length}');
      } else {
        debugPrint('   ⚠️ Salary Slip document URL is NULL or EMPTY - will not be saved');
      }
      
      if (bankStatementDocUrl != null && bankStatementDocUrl.toString().isNotEmpty) {
        final fileName = _extractFileNameFromUrl(bankStatementDocUrl.toString()) ?? 'bank_statement';
        documentsToInsert.add({
          'loan_id': loanId.toString(),  // Ensure it's a string
          'loan_type': loanType,
          'document_type': 'bank_statement',
          'file_name': fileName,
          'file_path': bankStatementDocUrl.toString(),
        });
        debugPrint('   ✅ Bank Statement document added - loan_id: $loanId, file_path length: ${bankStatementDocUrl.toString().length}');
      } else {
        debugPrint('   ⚠️ Bank Statement document URL is NULL or EMPTY - will not be saved');
      }
      
      if (passportPhotoUrl != null && passportPhotoUrl.toString().isNotEmpty) {
        final fileName = _extractFileNameFromUrl(passportPhotoUrl.toString()) ?? 'passport_photo';
        documentsToInsert.add({
          'loan_id': loanId.toString(),  // Ensure it's a string
          'loan_type': loanType,
          'document_type': 'passport_photo',
          'file_name': fileName,
          'file_path': passportPhotoUrl.toString(),
        });
        debugPrint('   ✅ Passport Photo document added - loan_id: $loanId, file_path length: ${passportPhotoUrl.toString().length}');
      } else {
        debugPrint('   ⚠️ Passport Photo document URL is NULL or EMPTY - will not be saved');
      }
      
      // CRITICAL: Log summary of documents to be saved
      debugPrint('📊 Document Summary:');
      debugPrint('   Total documents to insert: ${documentsToInsert.length}');
      debugPrint('   Document types: ${documentsToInsert.map((d) => d['document_type']).toList()}');
      
      // CRITICAL: Validate that all required documents are present
      final requiredTypes = ['aadhaar', 'pan', 'salary_slip', 'bank_statement', 'passport_photo'];
      final missingTypes = requiredTypes
          .where((type) => !documentsToInsert.any((d) => d['document_type'] == type))
          .toList();
      
      if (missingTypes.isNotEmpty) {
        debugPrint('❌ CRITICAL ERROR: Missing required documents!');
        debugPrint('   Missing document types: $missingTypes');
        debugPrint('   Only ${documentsToInsert.length} out of 5 required documents provided');
        debugPrint('   This loan application cannot be submitted without all required documents.');
        throw Exception('Missing required documents: ${missingTypes.join(", ")}. Please upload all required documents before submitting.');
      }
      
      if (documentsToInsert.length < 5) {
        debugPrint('   ⚠️ WARNING: Only ${documentsToInsert.length} out of 5 required documents will be saved!');
        debugPrint('   Missing document types: $missingTypes');
      } else {
        debugPrint('✅ All 5 required documents are present and will be saved');
      }
      
      // Verify all documents use the same loan_id
      final allUseSameLoanId = documentsToInsert.every((doc) => doc['loan_id'].toString() == loanId.toString());
      if (!allUseSameLoanId) {
        debugPrint('❌ ERROR: Not all documents use the same loan_id!');
        for (var doc in documentsToInsert) {
          debugPrint('   - ${doc['document_type']}: loan_id=${doc['loan_id']}');
        }
        throw Exception('Document loan_id mismatch detected. All documents must use the same loan_id.');
      }
      debugPrint('✅ Verified: All ${documentsToInsert.length} documents use the same loan_id: $loanId');
      
      // Insert all documents at once
      if (documentsToInsert.isNotEmpty) {
        debugPrint('📤 Inserting ${documentsToInsert.length} documents into loan_documents table');
        debugPrint('   Loan type: $loanType');
        debugPrint('   Loan ID: $loanId');
        
        try {
          // CRITICAL: Ensure loan_id is consistent for all documents before insert
          for (var doc in documentsToInsert) {
            doc['loan_id'] = loanId.toString(); // Force string conversion
            doc['loan_type'] = loanType; // Ensure loan_type is set
            debugPrint('   📄 Preparing: ${doc['document_type']} with loan_id=${doc['loan_id']}');
          }
          
          debugPrint('📤 Executing insert for ${documentsToInsert.length} documents...');
          final insertResult = await c.from('loan_documents').insert(documentsToInsert).select();
          debugPrint('✅ Insert operation completed');
          
          // Verify the inserted documents
          if (insertResult != null && insertResult.isNotEmpty) {
            final insertedDocs = (insertResult as List).cast<Map<String, dynamic>>();
            debugPrint('✅ Insert returned ${insertedDocs.length} documents');
            debugPrint('📋 Documents stored:');
            for (var doc in insertedDocs) {
              debugPrint('   ✅ ${doc['document_type']}: ${doc['file_name']}');
              debugPrint('      - ID: ${doc['id']}');
              debugPrint('      - Loan ID: ${doc['loan_id']}');
              debugPrint('      - File Path: ${doc['file_path']?.toString().substring(0, 60)}...');
            }
            
            // Verify by querying back - CRITICAL: Ensure documents are actually saved
            try {
              final documentTypes = documentsToInsert.map((d) => d['document_type'] as String).toList();
              
              // Wait a moment for database to commit
              await Future.delayed(const Duration(milliseconds: 500));
              
              // Try multiple query approaches to ensure we find the documents
              List<Map<String, dynamic>> verifiedDocs = [];
              
              // Approach 1: Direct query with loan_id
              try {
                final verifyResult = await c
                    .from('loan_documents')
                    .select('id, document_type, file_path, loan_id')
                    .eq('loan_id', loanId.toString());
                
                final allDocs = (verifyResult as List).cast<Map<String, dynamic>>();
                verifiedDocs = allDocs.where((doc) {
                  final docType = doc['document_type']?.toString() ?? '';
                  return documentTypes.contains(docType);
                }).toList();
                
                debugPrint('✅ Verification (direct): Found ${verifiedDocs.length} documents');
              } catch (e) {
                debugPrint('⚠️ Direct verification failed: $e');
              }
              
              // Approach 2: Query all and filter (fallback)
              if (verifiedDocs.isEmpty) {
                try {
                  final allResult = await c
                      .from('loan_documents')
                      .select('id, document_type, file_path, loan_id')
                      .order('uploaded_at', ascending: false)
                      .limit(100);
                  
                  final allDocs = (allResult as List).cast<Map<String, dynamic>>();
                  verifiedDocs = allDocs.where((doc) {
                    final docLoanId = doc['loan_id']?.toString().trim() ?? '';
                    final docType = doc['document_type']?.toString() ?? '';
                    final matchesLoanId = docLoanId == loanId.toString().trim() ||
                                        docLoanId.toLowerCase() == loanId.toString().toLowerCase();
                    return matchesLoanId && documentTypes.contains(docType);
                  }).toList();
                  
                  debugPrint('✅ Verification (filtered): Found ${verifiedDocs.length} documents');
                } catch (e) {
                  debugPrint('⚠️ Filtered verification failed: $e');
                }
              }
              
              debugPrint('📊 Final Verification Results:');
              debugPrint('   Expected document types: $documentTypes');
              debugPrint('   Found ${verifiedDocs.length} documents in database for loan $loanId');
              debugPrint('   Found document types: ${verifiedDocs.map((d) => d['document_type']).toList()}');
              
              // CRITICAL: If documents weren't found, this is a serious issue
              if (verifiedDocs.isEmpty && documentsToInsert.isNotEmpty) {
                debugPrint('❌ CRITICAL ERROR: Documents were inserted but NOT found in database!');
                debugPrint('   This means documents may not be properly linked to the loan.');
                debugPrint('   Loan ID used: $loanId');
                debugPrint('   Documents attempted: ${documentsToInsert.map((d) => d['document_type']).toList()}');
                // Don't throw here - let the application continue, but log the issue
              } else if (verifiedDocs.length < documentsToInsert.length) {
                debugPrint('⚠️ WARNING: Only ${verifiedDocs.length} out of ${documentsToInsert.length} documents found');
                debugPrint('   Missing types: ${documentTypes.where((t) => !verifiedDocs.any((d) => d['document_type'] == t)).toList()}');
              } else {
                debugPrint('✅ SUCCESS: All ${verifiedDocs.length} documents verified in database');
              }
            } catch (verifyError) {
              debugPrint('❌ Error during verification: $verifyError');
              debugPrint('   Stack trace: ${StackTrace.current}');
            }
          } else {
            debugPrint('⚠️ Insert returned empty result');
          }
        } catch (e) {
          debugPrint('❌ Error inserting documents: $e');
          debugPrint('❌ Error details: ${e.toString()}');
          debugPrint('❌ Error type: ${e.runtimeType}');
          debugPrint('❌ Loan ID used: $loanId');
          debugPrint('❌ Loan type: $loanType');
          debugPrint('❌ Documents that failed to insert:');
          for (var doc in documentsToInsert) {
            debugPrint('   - ${doc['document_type']}: loan_id=${doc['loan_id']}, file_path=${doc['file_path']?.toString().substring(0, 50) ?? "MISSING"}...');
          }
          
          // Try to insert documents one by one to identify which one fails
          if (documentsToInsert.length > 1) {
            debugPrint('🔄 Attempting to insert documents one by one...');
            int successCount = 0;
            for (var doc in documentsToInsert) {
              try {
                final singleResult = await c.from('loan_documents').insert(doc).select();
                if (singleResult != null && (singleResult as List).isNotEmpty) {
                  successCount++;
                  debugPrint('   ✅ Inserted: ${doc['document_type']}');
                } else {
                  debugPrint('   ⚠️ Insert returned empty for: ${doc['document_type']}');
                }
              } catch (singleError) {
                debugPrint('   ❌ Failed to insert ${doc['document_type']}: $singleError');
                debugPrint('      Document data: loan_id=${doc['loan_id']}, document_type=${doc['document_type']}');
              }
            }
            debugPrint('📊 Inserted $successCount out of ${documentsToInsert.length} documents');
            
            // If some succeeded, verify they're in the database
            if (successCount > 0) {
              try {
                final verifyAfterRetry = await c
                    .from('loan_documents')
                    .select('id, document_type')
                    .eq('loan_id', loanId);
                final verified = (verifyAfterRetry as List).cast<Map<String, dynamic>>();
                debugPrint('✅ After retry: Found ${verified.length} documents in database for loan $loanId');
              } catch (verifyErr) {
                debugPrint('⚠️ Could not verify after retry: $verifyErr');
              }
            }
          }
          
          // IMPORTANT: Re-throw the error so the user knows documents weren't saved
          // This ensures the application doesn't silently fail
          throw Exception('Failed to save documents to database. Documents may be in storage but not linked to loan. Error: $e');
        }
      } else {
        debugPrint('⚠️ No documents to insert - documents may not have been uploaded to storage');
      }
      
      debugPrint('Loan application submitted successfully');
    } catch (e) {
      debugPrint('❌ Error submitting loan application: $e');
      debugPrint('❌ Error stack: ${StackTrace.current}');
      
      // Enhanced error handling for RLS errors
      final errorString = e.toString().toLowerCase();
      if (errorString.contains('row-level security') || 
          errorString.contains('rls') || 
          errorString.contains('42501') ||
          errorString.contains('violates row-level security policy')) {
        final c = _client;
        if (c != null) {
          final currentUser = c.auth.currentUser;
          final session = c.auth.currentSession;
          debugPrint('🔍 RLS Error Diagnostics:');
          debugPrint('   User authenticated: ${currentUser != null}');
          debugPrint('   User ID: ${currentUser?.id ?? "N/A"}');
          debugPrint('   Session exists: ${session != null}');
          debugPrint('   Expected role: ${currentUser != null ? "authenticated" : "anon"}');
          debugPrint('');
          debugPrint('💡 To fix this:');
          debugPrint('   1. Run QUICK_FIX_LOANS_INSERT_RLS.sql in Supabase SQL Editor');
          debugPrint('   2. Verify policies exist: SELECT * FROM pg_policies WHERE tablename = \'loans\' AND cmd = \'INSERT\';');
          debugPrint('   3. If still failing, check if user is properly authenticated');
        }
      }
      
      throw Exception('Failed to submit loan application: $e');
    }
  }
  
  // Helper function to extract file name from URL
  String? _extractFileNameFromUrl(String url) {
    try {
      final uri = Uri.parse(url);
      final pathSegments = uri.pathSegments;
      if (pathSegments.isNotEmpty) {
        return pathSegments.last;
      }
      return null;
    } catch (e) {
      debugPrint('Error extracting file name from URL: $e');
      return null;
    }
  }
  
  // Save product loan ONLY to product_loans table (not to loans table)
  Future<String?> _saveProductLoanOnly(
    Map<String, dynamic> applicationData,
    Map<String, dynamic> loanData,
  ) async {
    final c = _client;
    if (c == null) {
      throw Exception('Supabase client not available');
    }

    try {
      debugPrint('Saving product loan to product_loans table...');
      
      // Build product loan data using loanData and adding product-specific fields
      final productLoanData = <String, dynamic>{};
      
      // Copy all loan data fields
      productLoanData.addAll(loanData);
      
      // Debug: Log referral code in loanData before copying
      debugPrint('📋 _saveProductLoanOnly - loanData contains referral_code: ${loanData['referral_code']}');
      debugPrint('   All loanData keys: ${loanData.keys.toList()}');
      
      // Add product-specific fields
      if (applicationData['productId'] != null) {
        productLoanData['product_id'] = applicationData['productId'];
      }
      
      if (applicationData['productName'] != null) {
        productLoanData['product_name'] = applicationData['productName'];
      } else if (applicationData['product_name'] != null) {
        productLoanData['product_name'] = applicationData['product_name'];
      } else {
        productLoanData['product_name'] = 'Product'; // Required field
      }
      
      // Product image URL (required) - try multiple sources
      String? productImageUrl;
      if (applicationData['productImageUrl'] != null && 
          applicationData['productImageUrl'].toString().isNotEmpty) {
        productImageUrl = applicationData['productImageUrl'].toString();
      } else if (applicationData['product_image_url'] != null && 
                 applicationData['product_image_url'].toString().isNotEmpty) {
        productImageUrl = applicationData['product_image_url'].toString();
      } else if (applicationData['productImage'] != null && 
                 applicationData['productImage'].toString().isNotEmpty) {
        productImageUrl = applicationData['productImage'].toString();
      }
      
      // For cart checkout, try to get image from cart items if not already set
      final isCartCheckout = applicationData['isCartCheckout'] == true;
      if ((productImageUrl == null || productImageUrl.isEmpty) && isCartCheckout) {
        final cartItems = applicationData['cartItems'] as List?;
        if (cartItems != null && cartItems.isNotEmpty) {
          try {
            final firstItem = cartItems.first;
            var product = firstItem['products'];
            if (product is List && product.isNotEmpty) {
              product = product.first;
            }
            if (product is Map) {
              final productMap = product as Map<String, dynamic>;
              productImageUrl = productMap['image_url']?.toString() ?? 
                               productMap['image']?.toString();
              if (productImageUrl != null && productImageUrl.isNotEmpty) {
                debugPrint('✅ Extracted product image from cart items: $productImageUrl');
              }
            }
          } catch (e) {
            debugPrint('⚠️ Could not extract product image from cart items: $e');
          }
        }
      }
      
      // If still no image URL and we have productId, try to fetch from products table
      if ((productImageUrl == null || productImageUrl.isEmpty) && applicationData['productId'] != null) {
        try {
          final productRes = await c
              .from('products')
              .select('image_url')
              .eq('id', applicationData['productId'])
              .maybeSingle();
          
          if (productRes != null && productRes['image_url'] != null) {
            productImageUrl = productRes['image_url'].toString();
            debugPrint('✅ Fetched product image from products table: $productImageUrl');
          }
        } catch (e) {
          debugPrint('⚠️ Could not fetch product image: $e');
        }
      }
      
      // For cart checkout, use first product's image if available, otherwise empty
      // For single product purchase, we should have an image URL
      productLoanData['product_image_url'] = productImageUrl ?? ''; // Required field
      debugPrint('💾 Saving product_image_url: ${productLoanData['product_image_url']}');
      
      // Product price (required)
      if (applicationData['productPrice'] != null) {
        productLoanData['product_price'] = applicationData['productPrice'];
      } else if (applicationData['loan_amount'] != null) {
        productLoanData['product_price'] = applicationData['loan_amount'];
      } else {
        productLoanData['product_price'] = 0; // Required field
      }
      
      // Product category (optional)
      if (applicationData['productCategory'] != null) {
        productLoanData['product_category'] = applicationData['productCategory'];
      }
      
      // Merchant ID
      if (applicationData['merchantId'] != null) {
        productLoanData['merchant_id'] = applicationData['merchantId'];
      }
      
      // Introduced by (if available)
      if (applicationData['who_referred'] != null || applicationData['merchant_id'] != null) {
        productLoanData['introduced_by'] = applicationData['who_referred'] ?? applicationData['merchant_id'];
      }
      
      // Downpayment details (for admin viewing)
      if (applicationData['downpayment_percentage'] != null) {
        productLoanData['downpayment_percentage'] = applicationData['downpayment_percentage'];
        debugPrint('💾 Saving downpayment_percentage: ${productLoanData['downpayment_percentage']}%');
      }
      
      if (applicationData['downpayment_amount'] != null) {
        productLoanData['downpayment_amount'] = applicationData['downpayment_amount'];
        debugPrint('💾 Saving downpayment_amount: ₹${productLoanData['downpayment_amount']}');
      }
      
      // Referral code (if provided and validated)
      // Check multiple possible keys for referral code
      String? referralCode;
      if (applicationData['referral_code'] != null && applicationData['referral_code'].toString().isNotEmpty) {
        referralCode = applicationData['referral_code'].toString().trim();
      } else if (loanData['referral_code'] != null && loanData['referral_code'].toString().isNotEmpty) {
        referralCode = loanData['referral_code'].toString().trim();
      }
      
      if (referralCode != null && referralCode.isNotEmpty) {
        productLoanData['referral_code'] = referralCode;
        debugPrint('💾 Saving referral_code: $referralCode');
        debugPrint('   Referral code source: applicationData=${applicationData['referral_code']}, loanData=${loanData['referral_code']}');
      } else {
        debugPrint('⚠️ No referral code found in applicationData or loanData');
        debugPrint('   applicationData keys: ${applicationData.keys.toList()}');
        debugPrint('   loanData keys: ${loanData.keys.toList()}');
      }
      
      // Remove pincode if it exists (database column is pin_code, not pincode)
      productLoanData.remove('pincode');
      
      // Final check: Ensure referral_code is in productLoanData before insert
      if (referralCode != null && referralCode.isNotEmpty) {
        productLoanData['referral_code'] = referralCode;
        debugPrint('✅ Final check - referral_code set in productLoanData: $referralCode');
      }
      
      debugPrint('📤 Inserting product loan data with keys: ${productLoanData.keys.toList()}');
      debugPrint('   referral_code in final data: ${productLoanData['referral_code']}');
      
      dynamic response;
      try {
        response = await c.from('product_loans').insert(productLoanData).select();
        
        if (response == null || response.isEmpty) {
          throw Exception('Failed to create product loan - no response from database');
        }
      } catch (e) {
        final errorString = e.toString().toLowerCase();
        if (errorString.contains('row-level security') || 
            errorString.contains('rls') || 
            errorString.contains('42501') ||
            errorString.contains('violates row-level security policy')) {
          debugPrint('❌ RLS Policy Error detected for product_loans table');
          throw Exception(
            'RLS Policy Error: Cannot submit loan application.\n\n'
            'To fix this:\n'
            '1. Open Supabase Dashboard → SQL Editor\n'
            '2. Run the script: FIX_PRODUCT_LOANS_RLS.sql\n'
            '3. This will create INSERT policies for product_loans table\n'
            '4. Try submitting your application again\n\n'
            'Error details: $e'
          );
        }
        rethrow;
      }
      
      final productLoanId = response[0]['id'] as String?;
      if (productLoanId == null) {
        throw Exception('Failed to get product loan ID from response');
      }
      
      debugPrint('✅ Product loan created successfully with ID: $productLoanId');
      
      // Decrease product stock after successful loan application submission
      // For cart checkout, decrease stock for all items
      // For single product purchase, decrease stock for that product
      // Note: isCartCheckout is already declared at line 3223 in this method
      if (isCartCheckout) {
        // Handle cart checkout - decrease stock for each item in cart
        final cartItems = applicationData['cartItems'] as List?;
        if (cartItems != null && cartItems.isNotEmpty) {
          for (var item in cartItems) {
            try {
              var product = item['products'];
              if (product is List && product.isNotEmpty) {
                product = product.first;
              }
              if (product is Map) {
                final productMap = product as Map<String, dynamic>;
                final productId = productMap['id']?.toString();
                final quantity = item['quantity'] as int? ?? 1;
                
                if (productId != null && productId.isNotEmpty) {
                  final stockDecreased = await decreaseProductStock(productId, quantity);
                  if (stockDecreased) {
                    debugPrint('✅ Stock decreased for cart item: $productId (quantity: $quantity)');
                  } else {
                    debugPrint('⚠️ Failed to decrease stock for cart item: $productId');
                  }
                }
              }
            } catch (e) {
              debugPrint('⚠️ Error decreasing stock for cart item: $e');
              // Continue with other items even if one fails
            }
          }
        }
      } else {
        // Single product purchase - decrease stock for the product
        final productId = applicationData['productId']?.toString();
        final quantity = applicationData['quantity'] as int? ?? 1;
        
        if (productId != null && productId.isNotEmpty) {
          try {
            final stockDecreased = await decreaseProductStock(productId, quantity);
            if (stockDecreased) {
              debugPrint('✅ Stock decreased for product: $productId (quantity: $quantity)');
            } else {
              debugPrint('⚠️ Failed to decrease stock for product: $productId');
            }
          } catch (e) {
            debugPrint('⚠️ Error decreasing stock for product: $e');
            // Don't throw - loan was submitted successfully, stock decrease is secondary
          }
        }
      }
      
      // Send notification to merchant about finance order
      final merchantId = applicationData['merchantId']?.toString();
      final productName = applicationData['productName'] ?? applicationData['product_name'] ?? 'Product';
      final productPrice = applicationData['productPrice'] ?? applicationData['loan_amount'] ?? 0.0;
      final orderId = 'FIN${DateTime.now().millisecondsSinceEpoch}';
      final customerName = applicationData['applicant_name'] ?? applicationData['first_name'];
      
      if (merchantId != null && merchantId.isNotEmpty) {
        try {
          await NotificationService.sendMerchantOrderNotification(
            merchantUserId: merchantId,
            productName: productName,
            amount: productPrice is num ? productPrice.toDouble() : double.tryParse(productPrice.toString()) ?? 0.0,
            orderId: orderId,
            paymentMethod: 'finance',
            customerName: customerName?.toString(),
          );
          debugPrint('✅ Merchant notification sent for finance order: $orderId');
        } catch (e) {
          debugPrint('❌ Error sending merchant notification for finance order: $e');
          // Don't throw error, notification failure shouldn't block loan creation
        }
      } else {
        debugPrint('⚠️ Merchant ID not found, skipping merchant notification for finance order');
      }
      
      return productLoanId;
    } catch (e) {
      debugPrint('❌ Error saving product loan: $e');
      rethrow; // Re-throw error since this is the only place product loans are saved
    }
  }


  Future<String?> uploadProfileImage(File file, String userId) async {
    final c = _client;
    if (c == null) {
      debugPrint('Supabase client is null, cannot upload profile image');
      throw Exception('Supabase client not configured. Please check your connection settings.');
    }
    
    try {
      debugPrint('Uploading profile image for user: $userId');
      
      // Try to use avatars bucket, fallback to loan_documents if avatars doesn't exist
      final String fileName = 'profile_${userId}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final String path = 'avatars/$userId/$fileName';
      
      try {
        // Try avatars bucket first
        final response = await c.storage
            .from('avatars')
            .upload(path, file, fileOptions: const FileOptions(upsert: true))
            .timeout(const Duration(seconds: 30));
        
        if (response.isNotEmpty) {
          final String publicUrl = c.storage
              .from('avatars')
              .getPublicUrl(path);
          debugPrint('Profile image uploaded successfully: $publicUrl');
          return publicUrl;
        }
      } catch (e) {
        debugPrint('Error with avatars bucket: $e');
        
        // Check if it's a network error
        if (e.toString().contains('Failed host lookup') || 
            e.toString().contains('No such host is known') ||
            e.toString().contains('Connection terminated') ||
            e.toString().contains('SocketException')) {
          debugPrint('Network error detected: $e');
          throw Exception('Network connection failed. Please check your internet connection and try again.');
        }
        
        // Check if it's an RLS policy error (403)
        final isRlsError = e.toString().contains('row-level security') || 
                          e.toString().contains('403') ||
                          e.toString().contains('Unauthorized') ||
                          e.toString().contains('policy');
        
        // Check if it's a bucket not found error (404)
        final isBucketNotFound = (e.toString().contains('Bucket') && 
                                 e.toString().contains('not found')) ||
                                 e.toString().contains('404') ||
                                 e.toString().contains('does not exist');
        
        if (isBucketNotFound || isRlsError) {
          debugPrint('Avatars bucket issue (${isBucketNotFound ? 'not found' : 'RLS policy'}), trying loan_documents bucket');
          
          // Fallback to loan_documents bucket
          try {
            final String fallbackPath = 'profile_images/$userId/$fileName';
            final response = await c.storage
                .from('loan_documents')
                .upload(fallbackPath, file, fileOptions: const FileOptions(upsert: true))
                .timeout(const Duration(seconds: 30));
            
            if (response.isNotEmpty) {
              final String publicUrl = c.storage
                  .from('loan_documents')
                  .getPublicUrl(fallbackPath);
              debugPrint('Profile image uploaded to fallback bucket: $publicUrl');
              return publicUrl;
            }
          } catch (fallbackError) {
            debugPrint('Error with fallback bucket: $fallbackError');
            
            // Check if fallback also has network error
            if (fallbackError.toString().contains('Failed host lookup') || 
                fallbackError.toString().contains('No such host is known') ||
                fallbackError.toString().contains('Connection terminated') ||
                fallbackError.toString().contains('SocketException')) {
              debugPrint('Network error in fallback bucket: $fallbackError');
              throw Exception('Network connection failed. Please check your internet connection and try again.');
            }
            
            // Check if fallback also has RLS or bucket issues
            final fallbackIsRlsError = fallbackError.toString().contains('row-level security') || 
                                      fallbackError.toString().contains('403') ||
                                      fallbackError.toString().contains('Unauthorized') ||
                                      fallbackError.toString().contains('policy');
            
            final fallbackIsBucketNotFound = (fallbackError.toString().contains('Bucket') && 
                                            fallbackError.toString().contains('not found')) ||
                                            fallbackError.toString().contains('404');
            
            if (fallbackIsRlsError || fallbackIsBucketNotFound) {
              String errorMessage = 'Storage setup required. ';
              if (fallbackIsBucketNotFound) {
                errorMessage += 'Please create an "avatars" bucket in Supabase Dashboard > Storage, then run the SQL script fix_storage_buckets.sql in your SQL Editor.';
              } else {
                errorMessage += 'Please run the SQL script fix_storage_buckets.sql in your Supabase SQL Editor to configure storage policies.';
              }
              debugPrint('Storage configuration error: $fallbackError');
              throw Exception(errorMessage);
            }
            
            debugPrint('Fallback bucket also failed: $fallbackError');
            throw Exception('Failed to upload profile image. Please try again later.');
          }
        } else {
          // Re-throw other errors
          rethrow;
        }
      }
      
      throw Exception('Upload completed but no URL was returned. Please try again.');
    } catch (e) {
      debugPrint('Error uploading profile image: $e');
      // Re-throw the error so the UI can handle it appropriately
      rethrow;
    }
  }

  Future<String?> uploadDocument(File file, String fileName, String userId, {String? userName}) async {
    final c = _client;
    if (c == null) {
      debugPrint('Supabase client is null, cannot upload document');
      throw Exception('Supabase client not configured. Please check your connection settings.');
    }
    
    try {
      debugPrint('📤 Uploading document to Supabase Storage');
      debugPrint('   File: $fileName');
      debugPrint('   User ID: $userId');
      debugPrint('   User Name: ${userName ?? "Not provided"}');
      final fileSize = await file.length();
      debugPrint('   File size: $fileSize bytes');
      
      // CRITICAL: All documents must be stored in loan_documents bucket
      // Storage structure: loan_documents/{userName}_{userId}/{fileName}
      // This ensures all documents for a user are organized in their own folder by name
      // 
      // IMPORTANT: Path should be {userName}_{userId}/{fileName} - NO nested loan_documents folder!
      // The bucket name is specified in .from('loan_documents'), so we don't include it in the path
      
      // Sanitize user name for folder name (remove special characters, spaces, etc.)
      String folderName;
      if (userName != null && userName.trim().isNotEmpty) {
        // Clean and sanitize user name for folder name
        final sanitizedName = userName
            .trim()
            .replaceAll(RegExp(r'[^\w\s-]'), '') // Remove special characters except word chars, spaces, hyphens
            .replaceAll(RegExp(r'\s+'), '_')    // Replace spaces with underscores
            .replaceAll(RegExp(r'_+'), '_')     // Replace multiple underscores with single
            .replaceAll(RegExp(r'^_|_$'), '');  // Remove leading/trailing underscores
        
        // Combine name with userId for uniqueness: {sanitizedName}_{userId}
        folderName = '${sanitizedName}_$userId';
      } else {
        // Fallback to userId if name not provided
        folderName = userId.trim().replaceAll(RegExp(r'[/\\]'), '');
      }
      
      // Clean folder name to ensure no extra slashes
      final cleanFolderName = folderName.replaceAll(RegExp(r'[/\\]'), '').trim();
      // Clean fileName to ensure no folder paths in filename
      final cleanFileName = fileName.trim().replaceAll(RegExp(r'[/\\]'), '').split('/').last.trim();
      
      // CRITICAL: Validate folder name is not empty (would store at root level)
      if (cleanFolderName.isEmpty) {
        throw Exception('ERROR: Folder name is empty. Cannot store files at bucket root. User name or ID must be provided.');
      }
      
      // CRITICAL: Validate file name is not empty
      if (cleanFileName.isEmpty) {
        throw Exception('ERROR: File name is empty. Cannot upload file without a name.');
      }
      
      // CRITICAL: Path must be exactly {folderName}/{fileName} - ensures files go into folder, not root!
      // The forward slash creates a folder structure in Supabase Storage
      final String path = '$cleanFolderName/$cleanFileName';
      
      // Validate path doesn't contain 'loan_documents' (would create nested folder)
      if (path.contains('loan_documents')) {
        throw Exception('ERROR: Path contains "loan_documents" which would create nested folder. Path should be: {folderName}/{fileName}');
      }
      
      // CRITICAL: Validate path starts with folder name (not empty, not just filename)
      if (!path.contains('/') || path.startsWith('/') || path.split('/').length < 2) {
        throw Exception('ERROR: Invalid path structure. Path must be: {folderName}/{fileName}. Got: $path');
      }
      
      debugPrint('   Storage structure: loan_documents/{userName}_{userId}/{fileName}');
      debugPrint('   Folder name: $cleanFolderName');
      debugPrint('   File name: $cleanFileName');
      debugPrint('   Full storage path: $path');
      debugPrint('   Bucket: loan_documents (bucket name, NOT in path)');
      debugPrint('   Final location: loan_documents/$path');
      
      // Upload with upsert option to overwrite if exists
      final response = await c.storage
          .from('loan_documents')  // CRITICAL: All documents go to loan_documents bucket
          .upload(path, file, fileOptions: const FileOptions(upsert: true))
          .timeout(const Duration(seconds: 30));
      
      if (response.isNotEmpty) {
        // Get public URL from storage
        final String publicUrl = c.storage
            .from('loan_documents')  // CRITICAL: All documents from loan_documents bucket
            .getPublicUrl(path);
        
        debugPrint('✅ Document uploaded successfully to loan_documents bucket');
        debugPrint('   Storage path: $path');
        debugPrint('   Bucket: loan_documents');
        debugPrint('   Public URL: $publicUrl');
        debugPrint('   URL length: ${publicUrl.length} characters');
        
        // Verify the URL contains loan_documents bucket
        if (!publicUrl.contains('loan_documents')) {
          debugPrint('⚠️ WARNING: URL does not contain loan_documents bucket name!');
          debugPrint('   URL: $publicUrl');
        }
        
        return publicUrl;
      }
      
      throw Exception('Upload response was empty');
    } catch (e) {
      debugPrint('❌ Error uploading document to Supabase Storage: $e');
      debugPrint('   Error type: ${e.runtimeType}');
      debugPrint('   Bucket: loan_documents');
      debugPrint('   User ID: $userId');
      debugPrint('   File name: $fileName');
      
      // Provide more specific error messages
      if (e.toString().contains('Bucket not found') || e.toString().contains('404')) {
        throw Exception('Storage bucket "loan_documents" not found. Please create it in Supabase Dashboard → Storage → Create Bucket → Name: loan_documents → Public: Yes');
      } else if (e.toString().contains('row-level security') || e.toString().contains('RLS') || e.toString().contains('403')) {
        throw Exception('Storage access denied. Please check RLS policies for loan_documents bucket. Go to Storage → loan_documents → Policies and ensure upload/read policies exist.');
      } else if (e.toString().contains('timeout')) {
        throw Exception('Upload timed out. Please check your internet connection and try again.');
      } else if (e.toString().contains('File size') || e.toString().contains('413')) {
        throw Exception('File size exceeds limit. Please use a smaller file.');
      } else {
        throw Exception('Failed to upload document to Supabase Storage (loan_documents bucket): ${e.toString()}');
      }
    }
  }

  // Upload document with custom path (for loan applications)
  // CRITICAL: All documents must be stored in loan_documents bucket
  Future<String?> uploadDocumentWithPath(File file, String path) async {
    final c = _client;
    if (c == null) {
      debugPrint('Supabase client is null, cannot upload document');
      return null;
    }
    
    try {
      debugPrint('📤 Uploading document with custom path');
      debugPrint('   Path: $path');
      debugPrint('   Bucket: loan_documents (ALL documents stored here)');
      
      // CRITICAL: Ensure all documents go to loan_documents bucket
      final response = await c.storage
          .from('loan_documents')  // CRITICAL: All documents in loan_documents bucket
          .upload(path, file);
      
      if (response.isNotEmpty) {
        final String publicUrl = c.storage
            .from('loan_documents')  // CRITICAL: All documents from loan_documents bucket
            .getPublicUrl(path);
        debugPrint('✅ Document uploaded successfully to loan_documents bucket: $publicUrl');
        
        // Verify the URL contains loan_documents bucket
        if (!publicUrl.contains('loan_documents')) {
          debugPrint('⚠️ WARNING: URL does not contain loan_documents bucket name!');
        }
        
        return publicUrl;
      }
      return null;
    } catch (e) {
      debugPrint('❌ Error uploading document: $e');
      debugPrint('   Bucket: loan_documents');
      debugPrint('   Path: $path');
      return null;
    }
  }

  Future<bool> saveDocumentReference(String userId, String documentType, String fileName, String fileUrl) async {
    final c = _client;
    if (c == null) {
      debugPrint('Supabase client is null, cannot save document reference');
      return false;
    }
    
    try {
      debugPrint('Saving document reference for user: $userId, type: $documentType');
      
      final documentData = {
        'user_id': userId,
        'document_type': documentType,
        'file_name': fileName,
        'file_url': fileUrl,
        'uploaded_at': DateTime.now().toIso8601String(),
      };
      
      final result = await c.from('user_documents').insert(documentData);
      debugPrint('Document reference saved successfully: $result');
      return true;
    } catch (e) {
      debugPrint('Error saving document reference: $e');
      return false;
    }
  }

  // Save loan document to loan_documents table
  Future<void> saveLoanDocument(Map<String, dynamic> documentData) async {
    final c = _client;
    if (c == null) {
      debugPrint('Supabase client is null, cannot save loan document');
      throw Exception('Supabase client not available');
    }
    
    try {
      debugPrint('Saving loan document: ${documentData['document_type']} for loan: ${documentData['loan_id']}');
      await c.from('loan_documents').insert(documentData);
      debugPrint('✅ Loan document saved successfully');
    } catch (e) {
      debugPrint('❌ Error saving loan document: $e');
      rethrow;
    }
  }

  // Update existing loan document in loan_documents table
  Future<void> updateLoanDocument(String documentId, Map<String, dynamic> documentData) async {
    final c = _client;
    if (c == null) {
      debugPrint('Supabase client is null, cannot update loan document');
      throw Exception('Supabase client not available');
    }
    
    try {
      debugPrint('Updating loan document: $documentId');
      // Remove id from documentData if present (we're updating by id, not inserting)
      final updateData = Map<String, dynamic>.from(documentData);
      updateData.remove('id');
      
      await c.from('loan_documents')
          .update(updateData)
          .eq('id', documentId);
      debugPrint('✅ Loan document updated successfully');
    } catch (e) {
      debugPrint('❌ Error updating loan document: $e');
      rethrow;
    }
  }

  // Delete document file from storage
  Future<void> deleteDocumentFromStorage(String filePath, String userId) async {
    final c = _client;
    if (c == null) {
      debugPrint('Supabase client is null, cannot delete document from storage');
      return;
    }
    
    try {
      // Extract the path from the full URL
      // URL format: https://...supabase.co/storage/v1/object/public/loan_documents/{userId}/{fileName}
      // We need: {userId}/{fileName} (bucket name is specified in .from())
      String? storagePath;
      
      // Try to extract from URL path segments
      try {
        final uri = Uri.parse(filePath);
        final pathSegments = uri.pathSegments;
        
        // Find the index of 'loan_documents' in the path
        final loanDocsIndex = pathSegments.indexOf('loan_documents');
        if (loanDocsIndex != -1 && loanDocsIndex < pathSegments.length - 1) {
          // Get everything after 'loan_documents'
          storagePath = pathSegments.sublist(loanDocsIndex + 1).join('/');
        } else if (pathSegments.isNotEmpty) {
          // If no 'loan_documents' found, try to find userId pattern
          // Look for a segment that matches userId or comes before a file name
          for (int i = 0; i < pathSegments.length - 1; i++) {
            if (pathSegments[i] == userId || pathSegments[i].length == userId.length) {
              storagePath = pathSegments.sublist(i).join('/');
              break;
            }
          }
        }
      } catch (e) {
        debugPrint('⚠️ Could not parse URL: $e');
      }
      
      // Fallback: try string splitting
      if (storagePath == null || storagePath.isEmpty) {
        if (filePath.contains('/loan_documents/')) {
          final parts = filePath.split('/loan_documents/');
          if (parts.length > 1) {
            storagePath = parts[1].split('?').first; // Remove query parameters
          }
        } else if (filePath.contains('$userId/')) {
          final parts = filePath.split('$userId/');
          if (parts.length > 1) {
            storagePath = '$userId/${parts[1].split('?').first}';
          }
        }
      }
      
      if (storagePath == null || storagePath.isEmpty) {
        debugPrint('⚠️ Could not extract storage path from: $filePath');
        debugPrint('   User ID: $userId');
        return;
      }
      
      debugPrint('🗑️ Deleting file from storage');
      debugPrint('   Original URL: $filePath');
      debugPrint('   Storage path: $storagePath');
      
      await c.storage
          .from('loan_documents')
          .remove([storagePath]);
      
      debugPrint('✅ File deleted from storage successfully');
    } catch (e) {
      debugPrint('❌ Error deleting document from storage: $e');
      // Don't throw - continue even if deletion fails (old file might already be deleted)
    }
  }

  // Fetch existing documents for a loan
  Future<List<Map<String, dynamic>>> getLoanDocuments(String loanId) async {
    final c = _client;
    if (c == null) {
      debugPrint('Supabase client is null, cannot fetch loan documents');
      return [];
    }
    
    try {
      debugPrint('🔍 Fetching documents for loan ID: $loanId (type: ${loanId.runtimeType})');
      
      // Normalize loanId - remove any whitespace and ensure it's a string
      final normalizedLoanId = loanId.toString().trim();
      debugPrint('   Normalized loan ID: $normalizedLoanId');
      
      // Try to fetch documents - handle both UUID string and direct UUID
      List<Map<String, dynamic>> documents = [];
      
      try {
        // First try with the normalized loanId (without loan_type filter to catch all)
        var query = c
            .from('loan_documents')
            .select('*')
            .eq('loan_id', normalizedLoanId);
        
        final res = await query.order('uploaded_at', ascending: false);
        
        documents = (res as List).cast<Map<String, dynamic>>();
        debugPrint('✅ Found ${documents.length} documents using direct loan_id match');
        
        // If no documents found, try without loan_type constraint (in case loan_type wasn't set)
        if (documents.isEmpty) {
          debugPrint('💡 No documents found with loan_id, checking all documents...');
          final allRes = await c
              .from('loan_documents')
              .select('*')
              .order('uploaded_at', ascending: false);
          
          final allDocs = (allRes as List).cast<Map<String, dynamic>>();
          final matchingDocs = allDocs.where((doc) {
            final docLoanId = doc['loan_id']?.toString().trim() ?? '';
            return docLoanId == normalizedLoanId || 
                   docLoanId.toLowerCase() == normalizedLoanId.toLowerCase() ||
                   docLoanId.replaceAll('-', '') == normalizedLoanId.replaceAll('-', '');
          }).toList();
          
          if (matchingDocs.isNotEmpty) {
            debugPrint('✅ Found ${matchingDocs.length} documents using fallback matching');
            documents = matchingDocs;
          }
        }
      } catch (e) {
        debugPrint('⚠️ Direct match failed: $e');
        // Try alternative: query all documents and filter in code
        try {
          final allRes = await c
              .from('loan_documents')
              .select('*')
              .order('uploaded_at', ascending: false);
          
          final allDocs = (allRes as List).cast<Map<String, dynamic>>();
          documents = allDocs.where((doc) {
            final docLoanId = doc['loan_id']?.toString().trim() ?? '';
            final matches = docLoanId == normalizedLoanId || 
                           docLoanId.toLowerCase() == normalizedLoanId.toLowerCase() ||
                           docLoanId.replaceAll('-', '') == normalizedLoanId.replaceAll('-', '');
            if (matches) {
              debugPrint('   ✅ Matched document: ${doc['document_type']} (loan_id: $docLoanId)');
            }
            return matches;
          }).toList();
          debugPrint('✅ Found ${documents.length} documents using filtered approach');
        } catch (e2) {
          debugPrint('❌ Filtered approach also failed: $e2');
        }
      }
      
      // If no documents found, try to find loan in database and retry with exact ID
      if (documents.isEmpty) {
        try {
          // Check product_loans table first (since this is likely a product loan)
          final productLoanCheck = await c
              .from('product_loans')
              .select('id')
              .eq('id', normalizedLoanId)
              .maybeSingle();
          
          if (productLoanCheck != null) {
            final productLoanId = productLoanCheck['id'];
            debugPrint('✅ Loan exists in product_loans table');
            debugPrint('   Product loan ID: $productLoanId (type: ${productLoanId.runtimeType})');
            
            // Try multiple formats to find documents
            final idVariants = [
              productLoanId.toString(),
              productLoanId.toString().toLowerCase(),
              productLoanId.toString().toUpperCase(),
            ];
            
            for (var variant in idVariants) {
              try {
                final productLoanDocs = await c
                    .from('loan_documents')
                    .select('*')
                    .eq('loan_id', variant)
                    .order('uploaded_at', ascending: false);
                final foundDocs = (productLoanDocs as List).cast<Map<String, dynamic>>();
                if (foundDocs.isNotEmpty) {
                  debugPrint('   ✅ Found ${foundDocs.length} documents using ID variant: $variant');
                  documents = foundDocs;
                  break;
                }
              } catch (e) {
                debugPrint('   ⚠️ Query failed for variant $variant: $e');
              }
            }
          } else {
            // Check loans table
            final loanCheck = await c
                .from('loans')
                .select('id')
                .eq('id', normalizedLoanId)
                .maybeSingle();
            
            if (loanCheck != null) {
              final loanId = loanCheck['id'];
              debugPrint('✅ Loan exists in loans table');
              debugPrint('   Loan ID: $loanId (type: ${loanId.runtimeType})');
              
              // Try multiple formats
              final idVariants = [
                loanId.toString(),
                loanId.toString().toLowerCase(),
                loanId.toString().toUpperCase(),
              ];
              
              for (var variant in idVariants) {
                try {
                  final loanDocs = await c
                      .from('loan_documents')
                      .select('*')
                      .eq('loan_id', variant)
                      .order('uploaded_at', ascending: false);
                  final foundDocs = (loanDocs as List).cast<Map<String, dynamic>>();
                  if (foundDocs.isNotEmpty) {
                    debugPrint('   ✅ Found ${foundDocs.length} documents using ID variant: $variant');
                    documents = foundDocs;
                    break;
                  }
                } catch (e) {
                  debugPrint('   ⚠️ Query failed for variant $variant: $e');
                }
              }
            } else {
              debugPrint('❌ Loan not found in either loans or product_loans table');
              debugPrint('   Searched for: $normalizedLoanId');
              
              // Last resort: Check all documents and see what loan_ids exist
              try {
                final sampleDocs = await c
                    .from('loan_documents')
                    .select('loan_id, document_type, loan_type')
                    .limit(50);
                
                debugPrint('📋 Sample loan_documents in database (first 50):');
                final uniqueLoanIds = <String>{};
                for (var doc in sampleDocs) {
                  final docLoanId = doc['loan_id']?.toString() ?? 'null';
                  uniqueLoanIds.add(docLoanId);
                  debugPrint('   - Loan ID: $docLoanId, Type: ${doc['document_type']}, Loan Type: ${doc['loan_type']}');
                }
                debugPrint('   Unique loan IDs found: ${uniqueLoanIds.length}');
              } catch (e) {
                debugPrint('❌ Error checking sample documents: $e');
              }
            }
          }
        } catch (e) {
          debugPrint('❌ Error checking loan existence: $e');
        }
      }
      
      // Debug: Log document details
      if (documents.isNotEmpty) {
        debugPrint('📄 Documents found:');
        for (var doc in documents) {
          debugPrint('  - Type: ${doc['document_type']}, URL: ${doc['file_path']?.toString().isNotEmpty == true ? "Present" : "Missing"}');
          debugPrint('    Loan ID in doc: ${doc['loan_id']} (type: ${doc['loan_id'].runtimeType})');
        }
      } else {
        debugPrint('⚠️ No documents found for loan ID: $loanId');
        debugPrint('💡 Checking if loan exists in database...');
        
        // Debug: Check if loan exists
        try {
          final loanCheck = await c
              .from('loans')
              .select('id')
              .eq('id', loanId)
              .maybeSingle();
          if (loanCheck != null) {
            debugPrint('✅ Loan exists in loans table');
          } else {
            // Check product_loans
            final productLoanCheck = await c
                .from('product_loans')
                .select('id')
                .eq('id', loanId)
                .maybeSingle();
            if (productLoanCheck != null) {
              debugPrint('✅ Loan exists in product_loans table');
            } else {
              debugPrint('❌ Loan not found in either loans or product_loans table');
            }
          }
        } catch (e) {
          debugPrint('⚠️ Could not verify loan existence: $e');
        }
      }
      
      return documents;
    } catch (e) {
      debugPrint('❌ Error fetching loan documents: $e');
      debugPrint('Error stack: ${StackTrace.current}');
      return [];
    }
  }

  Future<bool> createNotification(Map<String, dynamic> notificationData) async {
    final c = _client;
    if (c == null) {
      debugPrint('Supabase client is null, cannot create notification');
      return false;
    }
    
    try {
      debugPrint('Creating notification for user: ${notificationData['user_id']}');
      
      final result = await c.from('notifications').insert(notificationData);
      debugPrint('Notification created successfully: $result');
      return true;
    } catch (e) {
      debugPrint('Error creating notification: $e');
      return false;
    }
  }

  // Create referral loan application
  Future<void> createReferralLoan(Map<String, dynamic> referralData) async {
    final c = _client;
    if (c == null) {
      debugPrint('Supabase client is null, cannot create referral loan');
      throw Exception('Supabase client not available');
    }
    
    try {
      debugPrint('Creating referral loan application...');
      
      final result = await c.from('referral_loans').insert(referralData);
      debugPrint('✅ Referral loan application created successfully: $result');
    } catch (e) {
      debugPrint('❌ Error creating referral loan: $e');
      rethrow;
    }
  }

  // Fetch all referral loans for NBFC admin
  Future<List<Map<String, dynamic>>> fetchAllReferralLoans() async {
    final c = _client;
    if (c == null) {
      debugPrint('Supabase client is null, cannot fetch referral loans');
      return [];
    }
    
    try {
      debugPrint('Fetching all referral loans with merchant info...');
      
      // Try to fetch with join to users table for merchant info
      try {
        final res = await c.from('referral_loans')
            .select('''
              *,
              users:merchant_id (
                id,
                full_name,
                email,
                phone
              )
            ''')
            .order('created_at', ascending: false);
        
        final referralLoans = (res as List).cast<Map<String, dynamic>>();
        debugPrint('✅ Fetched ${referralLoans.length} referral loans with merchant info');
        return referralLoans;
      } catch (joinError) {
        debugPrint('Join failed, fetching without merchant info: $joinError');
        
        // Fallback: fetch without join
        final res = await c.from('referral_loans')
            .select('*')
            .order('created_at', ascending: false);
        
        final referralLoans = (res as List).cast<Map<String, dynamic>>();
        debugPrint('✅ Fetched ${referralLoans.length} referral loans without merchant info');
        return referralLoans;
      }
    } catch (e) {
      debugPrint('❌ Error fetching referral loans: $e');
      return [];
    }
  }

  // Update referral loan status
  Future<void> updateReferralLoanStatus(String referralId, String status, {String? rejectionReason, String? approvedBy}) async {
    final c = _client;
    if (c == null) {
      debugPrint('Supabase client is null, cannot update referral loan status');
      return;
    }
    
    try {
      debugPrint('Updating referral loan status: $referralId to $status');
      
      final updateData = {
        'status': status,
        'updated_at': DateTime.now().toIso8601String(),
      };
      
      if (status == 'rejected' && rejectionReason != null) {
        updateData['rejection_reason'] = rejectionReason;
      }
      
      if (status == 'approved' && approvedBy != null) {
        updateData['approved_by'] = approvedBy;
        updateData['approved_at'] = DateTime.now().toIso8601String();
      }
      
      await c.from('referral_loans').update(updateData).eq('id', referralId);
      debugPrint('✅ Referral loan status updated successfully');
    } catch (e) {
      debugPrint('❌ Error updating referral loan status: $e');
      rethrow;
    }
  }

  // Get current user ID from local session
  Future<String?> getCurrentUserId() async {
    try {
      // Try to get from local session first (since we're using local auth)
      final prefs = await SharedPreferences.getInstance();
      final userJson = prefs.getString('current_user');
      if (userJson != null) {
        final userData = jsonDecode(userJson);
        final userId = userData['id'] as String?;
        debugPrint('🛒 Got user ID from local session: $userId');
        return userId;
      }
      debugPrint('❌ No user found in local session');
      return null;
    } catch (e) {
      debugPrint('❌ Error getting current user ID: $e');
      return null;
    }
  }

  // User Loans Methods
  Future<List<Map<String, dynamic>>> fetchUserLoans() async {
    final c = _client;
    if (c == null) return [];
    
    try {
      final userId = await getCurrentUserId();
      if (userId == null) return [];
      
      final response = await c.from('loans')
          .select('*')
          .eq('user_id', userId)
          .order('created_at', ascending: false);
      
      return (response as List).cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint('Error fetching user loans: $e');
      return [];
    }
  }

  // Wallet Methods
  Future<Map<String, dynamic>> fetchUserWallet() async {
    final c = _client;
    if (c == null) return {'balance': 0.0};
    
    try {
      final userId = await getCurrentUserId();
      if (userId == null) return {'balance': 0.0};
      
      final response = await c.from('user_wallets')
          .select('*')
          .eq('user_id', userId)
          .single();
      
      return response as Map<String, dynamic>;
    } catch (e) {
      debugPrint('Error fetching user wallet: $e');
      return {'balance': 0.0};
    }
  }

  Future<List<Map<String, dynamic>>> fetchWalletTransactions() async {
    final c = _client;
    if (c == null) return [];
    
    try {
      final userId = await getCurrentUserId();
      if (userId == null) return [];
      
      final response = await c.from('wallet_transactions')
          .select('*')
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .limit(20);
      
      return (response as List).cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint('Error fetching wallet transactions: $e');
      return [];
    }
  }

  // Wishlist Methods
  Future<List<Map<String, dynamic>>> fetchUserWishlist() async {
    final c = _client;
    if (c == null) return [];
    
    try {
      final userId = await getCurrentUserId();
      if (userId == null) return [];
      
      final response = await c.from('wishlist')
          .select('*')
          .eq('user_id', userId)
          .order('created_at', ascending: false);
      
      return (response as List).cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint('Error fetching user wishlist: $e');
      return [];
    }
  }

  Future<void> addToWishlist(String productId, {String? productName, num? productPrice, String? productImageUrl}) async {
    final c = _client;
    if (c == null) return;
    
    try {
      final userId = await getCurrentUserId();
      if (userId == null) return;
      
      await c.from('wishlist').insert({
        'user_id': userId,
        'product_id': productId,
        'product_name': productName,
        'product_price': productPrice,
        'product_image_url': productImageUrl,
        'created_at': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      debugPrint('Error adding to wishlist: $e');
      rethrow;
    }
  }

  Future<void> removeFromWishlist(String productId) async {
    final c = _client;
    if (c == null) return;
    
    try {
      final userId = await getCurrentUserId();
      if (userId == null) return;
      
      await c.from('wishlist')
          .delete()
          .eq('user_id', userId)
          .eq('product_id', productId);
    } catch (e) {
      debugPrint('Error removing from wishlist: $e');
      rethrow;
    }
  }

  Future<void> clearWishlist() async {
    final c = _client;
    if (c == null) return;
    
    try {
      final userId = await getCurrentUserId();
      if (userId == null) return;
      
      await c.from('wishlist')
          .delete()
          .eq('user_id', userId);
    } catch (e) {
      debugPrint('Error clearing wishlist: $e');
      rethrow;
    }
  }

  // Cart Methods
  Future<List<Map<String, dynamic>>> fetchUserCart() async {
    final c = _client;
    if (c == null) {
      debugPrint('❌ Supabase client is null');
      return [];
    }
    
    try {
      final userId = await getCurrentUserId();
      debugPrint('🛒 Current user ID: $userId');
      if (userId == null) {
        debugPrint('❌ No user ID found - user may not be logged in');
        return [];
      }
      
      debugPrint('🛒 Fetching cart for user: $userId');
      
      // Try with products join first
      try {
        final response = await c.from('cart')
            .select('*, products(*)')
            .eq('user_id', userId)
            .order('created_at', ascending: false);
        
        debugPrint('🛒 Raw response type: ${response.runtimeType}');
        debugPrint('🛒 Raw response: $response');
        
        if (response == null) {
          debugPrint('⚠️ Response is null');
          return [];
        }
        
        final cartItems = (response as List).cast<Map<String, dynamic>>();
        debugPrint('🛒 Parsed cart items: ${cartItems.length} items');
        
        // Normalize products data - Supabase join might return array or object
        final normalizedItems = cartItems.map((item) {
          var products = item['products'];
          
          // If products is a list, take the first item
          if (products is List && products.isNotEmpty) {
            products = products.first;
          }
          // If products is null or empty map, fetch separately
          if (products == null || (products is Map && products.isEmpty)) {
            debugPrint('⚠️ Product data missing for cart item ${item['product_id']}, will fetch separately');
          }
          
          return {
            ...item,
            'products': products is Map ? products : {},
          };
        }).toList();
        
        // Log each item for debugging
        for (var i = 0; i < normalizedItems.length; i++) {
          final item = normalizedItems[i];
          final product = item['products'] as Map<String, dynamic>?;
          debugPrint('🛒 Item $i: cart_id=${item['id']}, product_id=${item['product_id']}, quantity=${item['quantity']}');
          debugPrint('🛒 Item $i products: ${product != null && product.isNotEmpty ? "Found" : "Missing"}');
          if (product != null && product.isNotEmpty) {
            debugPrint('🛒 Item $i product name: ${product['name']}');
          }
        }
        
        return normalizedItems;
      } catch (joinError) {
        debugPrint('⚠️ Products join failed: $joinError');
        debugPrint('🛒 Trying to fetch cart without product join...');
        
        // Fallback: fetch cart items without join, then fetch products separately
        final cartResponse = await c.from('cart')
            .select('*')
            .eq('user_id', userId)
            .order('created_at', ascending: false);
        
        final cartItems = (cartResponse as List).cast<Map<String, dynamic>>();
        debugPrint('🛒 Found ${cartItems.length} cart items without products');
        
        // Fetch products for each cart item
        final List<Map<String, dynamic>> enrichedItems = [];
        for (final item in cartItems) {
          try {
            final productId = item['product_id'];
            if (productId != null) {
              final productResponse = await c.from('products')
                  .select('*')
                  .eq('id', productId)
                  .maybeSingle();
              
              enrichedItems.add({
                ...item,
                'products': productResponse ?? {},
              });
            }
          } catch (e) {
            debugPrint('⚠️ Error fetching product ${item['product_id']}: $e');
            enrichedItems.add({
              ...item,
              'products': {},
            });
          }
        }
        
        return enrichedItems;
      }
    } catch (e) {
      debugPrint('❌ Error fetching user cart: $e');
      debugPrint('❌ Error stack trace: ${StackTrace.current}');
      return [];
    }
  }

  Future<void> addToCart(String productId, int quantity) async {
    final c = _client;
    if (c == null) {
      debugPrint('❌ Supabase client is null, cannot add to cart');
      throw Exception('Supabase client not initialized');
    }
    
    try {
      final userId = await getCurrentUserId();
      debugPrint('🛒 Adding to cart - User ID: $userId, Product ID: $productId, Quantity: $quantity');
      
      if (userId == null) {
        debugPrint('❌ No user ID found - cannot add to cart');
        throw Exception('User not logged in');
      }
      
      // Ensure productId is in correct format (UUID)
      String formattedProductId = productId;
      if (!productId.contains('-')) {
        // If it's not a UUID format, try to convert or use as-is
        debugPrint('⚠️ Product ID may not be in UUID format: $productId');
      }
      
      // Check if item already exists in cart
      debugPrint('🛒 Checking for existing cart item...');
      final existing = await c.from('cart')
          .select('*')
          .eq('user_id', userId)
          .eq('product_id', formattedProductId)
          .maybeSingle();
      
      debugPrint('🛒 Existing item: ${existing != null ? "Found (updating)" : "Not found (adding new)"}');
      
      if (existing != null) {
        // Update quantity by adding to existing quantity
        final currentQuantity = existing['quantity'] as int? ?? 0;
        final newQuantity = currentQuantity + quantity;
        debugPrint('🛒 Updating existing cart item quantity from $currentQuantity to $newQuantity');
        final updateResponse = await c.from('cart')
            .update({'quantity': newQuantity})
            .eq('user_id', userId)
            .eq('product_id', formattedProductId)
            .select();
        debugPrint('🛒 Update response: $updateResponse');
        debugPrint('✅ Cart item quantity updated successfully');
      } else {
        // Add new item
        debugPrint('🛒 Inserting new cart item...');
        final insertData = {
          'user_id': userId.toString(), // Ensure it's a string
          'product_id': formattedProductId.toString(), // Ensure it's a string/UUID
          'quantity': quantity,
        };
        debugPrint('🛒 Insert data: $insertData');
        debugPrint('🛒 Insert data types - user_id: ${insertData['user_id'].runtimeType}, product_id: ${insertData['product_id'].runtimeType}');
        
        try {
          final insertResponse = await c.from('cart')
              .insert(insertData)
              .select();
          debugPrint('🛒 Insert response: $insertResponse');
          debugPrint('✅ Cart item added successfully');
        } catch (insertError) {
          debugPrint('❌ Insert failed: $insertError');
          debugPrint('❌ Insert error type: ${insertError.runtimeType}');
          debugPrint('❌ Insert error details: ${insertError.toString()}');
          rethrow;
        }
      }
      
      // Verify the item was saved by immediately fetching it
      debugPrint('🛒 Verifying cart item was saved...');
      final verifyResult = await c.from('cart')
          .select('*')
          .eq('user_id', userId)
          .eq('product_id', formattedProductId)
          .maybeSingle();
      if (verifyResult != null) {
        debugPrint('✅ Verified: Cart item exists in database');
        debugPrint('🛒 Verified item: $verifyResult');
      } else {
        debugPrint('⚠️ WARNING: Cart item was not found after insert/update!');
      }
    } catch (e, stackTrace) {
      debugPrint('❌ Error adding to cart: $e');
      debugPrint('❌ Error type: ${e.runtimeType}');
      debugPrint('❌ Error stack: $stackTrace');
      rethrow;
    }
  }

  Future<void> removeFromCart(String productId) async {
    final c = _client;
    if (c == null) return;
    
    try {
      final userId = await getCurrentUserId();
      if (userId == null) return;
      
      await c.from('cart')
          .delete()
          .eq('user_id', userId)
          .eq('product_id', productId);
    } catch (e) {
      debugPrint('Error removing from cart: $e');
      rethrow;
    }
  }

  Future<void> updateCartItemQuantity(String productId, int quantity) async {
    final c = _client;
    if (c == null) return;
    
    try {
      final userId = await getCurrentUserId();
      if (userId == null) return;
      
      if (quantity <= 0) {
        await removeFromCart(productId);
      } else {
        await c.from('cart')
            .update({'quantity': quantity})
            .eq('user_id', userId)
            .eq('product_id', productId);
      }
    } catch (e) {
      debugPrint('Error updating cart item quantity: $e');
      rethrow;
    }
  }

  Future<void> clearCart() async {
    final c = _client;
    if (c == null) {
      debugPrint('❌ [clearCart] Supabase client is null');
      return;
    }
    
    try {
      final userId = await getCurrentUserId();
      debugPrint('🛒 [clearCart] Current user ID: $userId');
      if (userId == null) {
        debugPrint('❌ [clearCart] No user ID found - user may not be logged in');
        return;
      }
      
      debugPrint('🛒 [clearCart] Attempting to delete all cart items for user: $userId');
      
      // Delete all cart items for this user
      final response = await c.from('cart')
          .delete()
          .eq('user_id', userId)
          .select();
      
      debugPrint('✅ [clearCart] Successfully deleted cart items. Response: $response');
    } catch (e, stackTrace) {
      debugPrint('❌ [clearCart] Error clearing cart: $e');
      debugPrint('❌ [clearCart] Error type: ${e.runtimeType}');
      debugPrint('❌ [clearCart] Stack trace: $stackTrace');
      rethrow;
    }
  }

  /// Save order to purchase_history table
  Future<void> saveOrder({
    required String userId,
    required String orderId,
    required String productName,
    required double productPrice,
    String? productImageUrl,
    int quantity = 1,
    required double totalAmount,
    String paymentStatus = 'completed',
    String orderStatus = 'processing',
    String? productId,
    String? merchantId,
  }) async {
    final c = _client;
    if (c == null) {
      debugPrint('⚠️ Cannot save order: Supabase client not available');
      return;
    }

    try {
      final orderData = {
        'user_id': userId,
        'order_id': orderId,
        'product_name': productName,
        'product_price': productPrice,
        'product_image_url': productImageUrl,
        'quantity': quantity,
        'total_amount': totalAmount,
        'payment_status': paymentStatus,
        'order_status': orderStatus,
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      };

      // Add optional fields if available
      if (productId != null) {
        orderData['product_id'] = productId;
      }
      if (merchantId != null) {
        orderData['merchant_id'] = merchantId;
      }

      debugPrint('💾 Saving order to purchase_history: $orderData');
      await c.from('purchase_history').insert(orderData);
      debugPrint('✅ Order saved successfully: $orderId');
      
      // Send transaction notification
      try {
        await NotificationService.sendTransactionNotification(
          transactionType: 'payment',
          amount: totalAmount,
          transactionId: orderId,
          orderId: orderId,
          description: 'Payment for $productName',
        );
        debugPrint('✅ Transaction notification sent for order: $orderId');
      } catch (e) {
        debugPrint('⚠️ Error sending transaction notification: $e');
        // Don't throw - notification failure shouldn't block order saving
      }
    } catch (e) {
      debugPrint('❌ Error saving order: $e');
      // Don't throw error, order saving failure shouldn't block payment
    }
  }

  /// Decrease product stock quantity after purchase
  Future<bool> decreaseProductStock(String productId, int quantity) async {
    final c = _client;
    if (c == null) return false;
    
    try {
      // First, get current stock
      final productRes = await c.from('products')
          .select('stock_qty, stock_quantity, stock, merchant_id, name')
          .eq('id', productId)
          .maybeSingle();
      
      if (productRes == null) {
        debugPrint('❌ Product not found: $productId');
        return false;
      }
      
      // Get current stock from any available field
      final currentStockQty = productRes['stock_qty'] ?? 
                              productRes['stock_quantity'] ?? 
                              productRes['stock'] ?? 
                              0;
      final stockQty = (currentStockQty is int) ? currentStockQty : 
                      (currentStockQty is num) ? currentStockQty.toInt() : 
                      int.tryParse(currentStockQty.toString()) ?? 0;
      
      // Calculate new stock
      final newStock = stockQty - quantity;
      final finalStock = newStock < 0 ? 0 : newStock;
      
      // Update stock - try multiple field names
      final updateData = <String, dynamic>{};
      if (productRes.containsKey('stock_qty')) {
        updateData['stock_qty'] = finalStock;
      }
      if (productRes.containsKey('stock_quantity')) {
        updateData['stock_quantity'] = finalStock;
      }
      if (productRes.containsKey('stock')) {
        updateData['stock'] = finalStock;
      }
      
      if (updateData.isEmpty) {
        // If no stock field found, try to update stock_qty by default
        updateData['stock_qty'] = finalStock;
      }
      
      await c.from('products')
          .update(updateData)
          .eq('id', productId);
      
      debugPrint('✅ Stock updated for product $productId: $stockQty → $finalStock (decreased by $quantity)');
      
      // Check if product is now out of stock and notify merchant
      if (finalStock == 0 && stockQty > 0) {
        final merchantId = productRes['merchant_id']?.toString();
        final productName = productRes['name']?.toString() ?? 'Product';
        
        if (merchantId != null && merchantId.isNotEmpty) {
          // Send notification to merchant
          await createNotification({
            'user_id': merchantId,
            'title': 'Product Out of Stock',
            'message': '"$productName" is now out of stock. Please restock to continue selling.',
            'type': 'warning',
          });
          debugPrint('📢 Out of stock notification sent to merchant: $merchantId');
        }
      }
      
      return true;
    } catch (e) {
      debugPrint('❌ Error decreasing product stock: $e');
      return false;
    }
  }

  /// Get user orders from purchase_history and product_loans tables
  Future<List<Map<String, dynamic>>> getUserOrders(String userId) async {
    final c = _client;
    if (c == null) return [];
    
    try {
      final List<Map<String, dynamic>> allOrders = [];
      
      // Fetch direct payment orders from purchase_history table
      try {
        final purchaseHistoryRes = await c
            .from('purchase_history')
            .select('*')
            .eq('user_id', userId)
            .order('created_at', ascending: false);
        
        final purchaseOrders = (purchaseHistoryRes as List).cast<Map<String, dynamic>>();
        debugPrint('🛍️ Fetched ${purchaseOrders.length} direct payment orders for user: $userId');
        
        // Normalize purchase_history orders
        for (var order in purchaseOrders) {
          final normalizedOrder = Map<String, dynamic>.from(order);
          normalizedOrder['order_type'] = 'direct_payment';
          // Map order_status to standard format
          if (normalizedOrder['order_status'] == null) {
            normalizedOrder['order_status'] = normalizedOrder['status'] ?? 'processing';
          }
          allOrders.add(normalizedOrder);
        }
      } catch (e) {
        debugPrint('⚠️ Error fetching from purchase_history table: $e');
      }
      
      // Fetch finance orders from product_loans table
      try {
        final productLoansRes = await c
            .from('product_loans')
            .select('*')
            .eq('user_id', userId)
            .order('created_at', ascending: false);
        
        final productLoans = (productLoansRes as List).cast<Map<String, dynamic>>();
        debugPrint('💰 Fetched ${productLoans.length} finance orders for user: $userId');
        
        // Normalize product_loans to order format
        for (var loan in productLoans) {
          final loanIdStr = loan['id']?.toString() ?? '';
          final orderId = loanIdStr.isNotEmpty 
              ? 'FIN${loanIdStr.length >= 8 ? loanIdStr.substring(0, 8) : loanIdStr}' 
              : 'FIN${DateTime.now().millisecondsSinceEpoch}';
          final normalizedOrder = {
            'id': loan['id'],
            'order_id': orderId,
            'user_id': loan['user_id'], // Include user_id
            'product_name': loan['product_name'] ?? 'Product',
            'product_price': loan['product_price'] ?? loan['loan_amount'] ?? 0.0,
            'product_image_url': loan['product_image_url'],
            'total_amount': loan['product_price'] ?? loan['loan_amount'] ?? 0.0,
            'quantity': 1,
            'payment_status': loan['status']?.toString().toLowerCase() == 'approved' ? 'completed' : 'pending',
            'order_status': _mapLoanStatusToOrderStatus(loan['status']?.toString() ?? 'pending'),
            'created_at': loan['created_at'],
            'order_type': 'finance',
            'loan_id': loan['id'],
            // Include user details from loan if available
            'first_name': loan['first_name'],
            'applicant_name': loan['first_name'] != null && loan['last_name'] != null 
                ? '${loan['first_name']} ${loan['last_name']}'.trim()
                : loan['first_name'],
            'address': loan['address'],
            'mobile_primary': loan['mobile_primary'],
            'phone': loan['mobile_primary'],
          };
          allOrders.add(normalizedOrder);
        }
      } catch (e) {
        debugPrint('⚠️ Error fetching from product_loans table: $e');
      }
      
      // Sort all orders by created_at (most recent first)
      allOrders.sort((a, b) {
        final dateA = a['created_at']?.toString() ?? '';
        final dateB = b['created_at']?.toString() ?? '';
        return dateB.compareTo(dateA); // Descending order
      });
      
      debugPrint('✅ Total ${allOrders.length} orders found for user: $userId');
      return allOrders;
    } catch (e) {
      debugPrint('❌ Error fetching user orders: $e');
      return [];
    }
  }

  /// Map loan status to order status
  String _mapLoanStatusToOrderStatus(String loanStatus) {
    final status = loanStatus.toLowerCase();
    if (status == 'approved') {
      return 'processing';
    } else if (status == 'pending') {
      return 'processing';
    } else if (status == 'rejected' || status == 'cancelled') {
      return 'cancelled';
    } else {
      return 'processing';
    }
  }

  /// Collect all user data for export/download
  Future<Map<String, dynamic>> collectAllUserData() async {
    final c = _client;
    if (c == null) {
      throw Exception('Supabase client not configured');
    }

    try {
      final userId = await getCurrentUserId();
      if (userId == null) {
        throw Exception('User not authenticated');
      }

      debugPrint('📦 Collecting all user data for user: $userId');

      // Collect all data in parallel
      final results = await Future.wait([
        // Profile information
        getUserById(userId).then((user) => user ?? {}),
        // Orders
        getUserOrders(userId),
        // Loan applications
        getUserLoanApplicationsById(userId),
        // Wishlist
        fetchUserWishlist(),
        // Wallet
        fetchUserWallet(),
        // Wallet transactions
        fetchWalletTransactions(),
      ]);

      final userProfile = results[0] as Map<String, dynamic>;
      final orders = results[1] as List<Map<String, dynamic>>;
      final loanApplications = results[2] as List<Map<String, dynamic>>;
      final wishlist = results[3] as List<Map<String, dynamic>>;
      final wallet = results[4] as Map<String, dynamic>;
      final walletTransactions = results[5] as List<Map<String, dynamic>>;

      // Fetch addresses directly from Supabase
      List<Map<String, dynamic>> addresses = [];
      try {
        final addressesRes = await c
            .from('addresses')
            .select('*')
            .eq('user_id', userId)
            .order('created_at', ascending: false);
        addresses = (addressesRes as List).cast<Map<String, dynamic>>();
      } catch (e) {
        debugPrint('⚠️ Error fetching addresses: $e');
      }

      // Compile all data
      final allUserData = {
        'export_date': DateTime.now().toIso8601String(),
        'user_id': userId,
        'profile_information': {
          'id': userProfile['id'],
          'email': userProfile['email'],
          'full_name': userProfile['full_name'] ?? userProfile['name'],
          'phone': userProfile['phone'],
          'role': userProfile['role'],
          'address': userProfile['address'],
          'avatar_url': userProfile['avatar_url'],
          'created_at': userProfile['created_at'],
          'updated_at': userProfile['updated_at'],
        },
        'orders': orders.map((order) {
          // Remove sensitive data and format for export
          final exportOrder = Map<String, dynamic>.from(order);
          // Remove internal IDs and keep only necessary info
          exportOrder.remove('password_hash');
          return exportOrder;
        }).toList(),
        'loan_applications': loanApplications.map((loan) {
          final exportLoan = Map<String, dynamic>.from(loan);
          // Mask sensitive information
          if (exportLoan['pan_number'] != null) {
            final pan = exportLoan['pan_number'].toString();
            if (pan.length > 4) {
              exportLoan['pan_number'] = '${pan.substring(0, 2)}****${pan.substring(pan.length - 2)}';
            }
          }
          if (exportLoan['aadhaar_number'] != null) {
            final aadhaar = exportLoan['aadhaar_number'].toString();
            if (aadhaar.length > 4) {
              exportLoan['aadhaar_number'] = '${aadhaar.substring(0, 4)}****${aadhaar.substring(aadhaar.length - 4)}';
            }
          }
          if (exportLoan['account_number'] != null) {
            final account = exportLoan['account_number'].toString();
            if (account.length > 4) {
              exportLoan['account_number'] = '****${account.substring(account.length - 4)}';
            }
          }
          return exportLoan;
        }).toList(),
        'wishlist': wishlist,
        'addresses': addresses.map((addr) {
          final exportAddr = Map<String, dynamic>.from(addr);
          exportAddr.remove('id'); // Remove internal ID
          return exportAddr;
        }).toList(),
        'wallet': wallet,
        'wallet_transactions': walletTransactions,
        'summary': {
          'total_orders': orders.length,
          'total_loan_applications': loanApplications.length,
          'total_wishlist_items': wishlist.length,
          'total_addresses': addresses.length,
          'wallet_balance': wallet['balance'] ?? 0.0,
          'total_wallet_transactions': walletTransactions.length,
        },
      };

      debugPrint('✅ Successfully collected all user data');
      debugPrint('   - Orders: ${orders.length}');
      debugPrint('   - Loan Applications: ${loanApplications.length}');
      debugPrint('   - Wishlist Items: ${wishlist.length}');
      debugPrint('   - Addresses: ${addresses.length}');
      debugPrint('   - Wallet Transactions: ${walletTransactions.length}');

      return allUserData;
    } catch (e) {
      debugPrint('❌ Error collecting user data: $e');
      rethrow;
    }
  }

  // Fetch EMI payment statuses for a loan
  // Also checks product_loan_id for product loans
  Future<Map<int, String>> getEmiPaymentStatuses(String loanId) async {
    final c = _client;
    if (c == null) return {};
    
    try {
      // First try with loan_id
      final res = await c
          .from('emi_statuses')
          .select('installment_index, status')
          .eq('loan_id', loanId)
          .order('installment_index', ascending: true);
      
      final statuses = (res as List).cast<Map<String, dynamic>>();
      final statusMap = <int, String>{};
      
      if (statuses.isEmpty) {
        // Try with product_loan_id if the table has that column
        try {
          final res2 = await c
              .from('emi_statuses')
              .select('installment_index, status, product_loan_id')
              .or('loan_id.eq.$loanId,product_loan_id.eq.$loanId')
              .order('installment_index', ascending: true);
          
          final statuses2 = (res2 as List).cast<Map<String, dynamic>>();
          debugPrint('📋 Found ${statuses2.length} records in emi_statuses (with product_loan_id check) for: $loanId');
          
          for (var status in statuses2) {
            final index = status['installment_index'] as int?;
            final statusValue = status['status'] as String?;
            if (index != null && statusValue != null) {
              statusMap[index] = statusValue;
            }
          }
        } catch (e2) {
          debugPrint('⚠️ Error fetching from emi_statuses with product_loan_id: $e2');
        }
      } else {
        for (var status in statuses) {
          final index = status['installment_index'] as int?;
          final statusValue = status['status'] as String?;
          if (index != null && statusValue != null) {
            statusMap[index] = statusValue;
          }
        }
      }
      
      debugPrint('✅ Fetched ${statusMap.length} EMI payment statuses for loan: $loanId');
      return statusMap;
    } catch (e) {
      debugPrint('❌ Error fetching EMI payment statuses: $e');
      return {};
    }
  }

  // Fetch product EMI statuses - checks product_emi_statuses table first, then emi_statuses
  Future<Map<int, String>> getProductEmiStatuses(String productLoanId) async {
    final c = _client;
    if (c == null) return {};
    
    try {
      // First, try to fetch from product_emi_statuses table (if it exists)
      try {
        final res = await c
            .from('product_emi_statuses')
            .select('installment_index, status')
            .eq('product_loan_id', productLoanId)
            .order('installment_index', ascending: true);
        
        final statuses = (res as List).cast<Map<String, dynamic>>();
        final statusMap = <int, String>{};
        
        for (var status in statuses) {
          final index = status['installment_index'] as int?;
          final statusValue = status['status'] as String?;
          if (index != null && statusValue != null) {
            statusMap[index] = statusValue;
          }
        }
        
        if (statusMap.isNotEmpty) {
          debugPrint('✅ Fetched ${statusMap.length} product EMI statuses from product_emi_statuses table');
          return statusMap;
        }
      } catch (e) {
        debugPrint('⚠️ product_emi_statuses table may not exist or error: $e');
      }
      
      // Fallback to emi_statuses table with product_loan_id
      return await getEmiPaymentStatuses(productLoanId);
    } catch (e) {
      debugPrint('❌ Error fetching product EMI statuses: $e');
      return {};
    }
  }

  // Fetch EMI payment statuses and amounts from emi_status_audit table for product loans
  // Returns a map with installment_index as key and a map containing status and amount
  // Also checks emi_statuses table as fallback
  // Tries both loan_id and product_loan_id to handle different table structures
  Future<Map<int, Map<String, dynamic>>> getProductEmiPaymentAudit(String loanId) async {
    final c = _client;
    if (c == null) return {};
    
    final auditMap = <int, Map<String, dynamic>>{};
    
    try {
      // First, try to fetch from emi_status_audit table using loan_id
      try {
        final auditRes = await c
            .from('emi_status_audit')
            .select('installment_index, new_status, amount_affected, changed_at')
            .eq('loan_id', loanId)
            .order('installment_index', ascending: true)
            .order('changed_at', ascending: false); // Most recent first
        
        final audits = (auditRes as List).cast<Map<String, dynamic>>();
        debugPrint('📋 Found ${audits.length} records in emi_status_audit for loan_id: $loanId');
        
        // Group by installment_index and get the latest status and amount
        for (var audit in audits) {
          final index = audit['installment_index'] as int?;
          if (index == null) continue;
          
          // Only keep the first (most recent) record for each installment
          if (!auditMap.containsKey(index)) {
            final status = audit['new_status'] as String? ?? 'Pending';
            final amount = audit['amount_affected'];
            
            auditMap[index] = {
              'status': status,
              'amount': amount != null ? (amount is num ? amount.toDouble() : double.tryParse(amount.toString())) : null,
              'changed_at': audit['changed_at'],
            };
            debugPrint('   Installment $index: status=$status, amount=$amount');
          }
        }
      } catch (e) {
        debugPrint('⚠️ Error fetching from emi_status_audit with loan_id: $e');
      }
      
      // If no records found, try with product_loan_id (in case the table has a product_loan_id column)
      if (auditMap.isEmpty) {
        try {
          // Check if emi_status_audit has product_loan_id column
          final auditRes2 = await c
              .from('emi_status_audit')
              .select('installment_index, new_status, amount_affected, changed_at, product_loan_id')
              .or('loan_id.eq.$loanId,product_loan_id.eq.$loanId')
              .order('installment_index', ascending: true)
              .order('changed_at', ascending: false);
          
          final audits2 = (auditRes2 as List).cast<Map<String, dynamic>>();
          debugPrint('📋 Found ${audits2.length} records in emi_status_audit (with product_loan_id check) for: $loanId');
          
          for (var audit in audits2) {
            final index = audit['installment_index'] as int?;
            if (index == null) continue;
            
            if (!auditMap.containsKey(index)) {
              final status = audit['new_status'] as String? ?? 'Pending';
              final amount = audit['amount_affected'];
              
              auditMap[index] = {
                'status': status,
                'amount': amount != null ? (amount is num ? amount.toDouble() : double.tryParse(amount.toString())) : null,
                'changed_at': audit['changed_at'],
              };
              debugPrint('   Installment $index: status=$status, amount=$amount');
            }
          }
        } catch (e) {
          debugPrint('⚠️ Error fetching from emi_status_audit with product_loan_id: $e');
        }
      }
      
      // If no audit records found, try emi_statuses table as fallback
      if (auditMap.isEmpty) {
        try {
          // First try with loan_id
          final statusRes = await c
              .from('emi_statuses')
              .select('installment_index, status')
              .eq('loan_id', loanId)
              .order('installment_index', ascending: true);
          
          final statuses = (statusRes as List).cast<Map<String, dynamic>>();
          debugPrint('📋 Found ${statuses.length} records in emi_statuses (loan_id) for loan: $loanId');
          
          if (statuses.isEmpty) {
            // Try with product_loan_id if the table has that column
            try {
              final statusRes2 = await c
                  .from('emi_statuses')
                  .select('installment_index, status, product_loan_id')
                  .or('loan_id.eq.$loanId,product_loan_id.eq.$loanId')
                  .order('installment_index', ascending: true);
              
              final statuses2 = (statusRes2 as List).cast<Map<String, dynamic>>();
              debugPrint('📋 Found ${statuses2.length} records in emi_statuses (with product_loan_id check) for: $loanId');
              
              for (var status in statuses2) {
                final index = status['installment_index'] as int?;
                final statusValue = status['status'] as String?;
                if (index != null && statusValue != null) {
                  auditMap[index] = {
                    'status': statusValue,
                    'amount': null, // emi_statuses doesn't have amount
                    'changed_at': null,
                  };
                  debugPrint('   Installment $index: status=$statusValue');
                }
              }
            } catch (e2) {
              debugPrint('⚠️ Error fetching from emi_statuses with product_loan_id: $e2');
            }
          } else {
            for (var status in statuses) {
              final index = status['installment_index'] as int?;
              final statusValue = status['status'] as String?;
              if (index != null && statusValue != null) {
                auditMap[index] = {
                  'status': statusValue,
                  'amount': null, // emi_statuses doesn't have amount
                  'changed_at': null,
                };
                debugPrint('   Installment $index: status=$statusValue');
              }
            }
          }
        } catch (e) {
          debugPrint('⚠️ Error fetching from emi_statuses: $e');
        }
      }
      
      debugPrint('✅ Fetched ${auditMap.length} EMI payment records for loan: $loanId');
      if (auditMap.isEmpty) {
        debugPrint('⚠️ WARNING: No EMI payment records found in database for loan: $loanId');
        debugPrint('   This means all installments will show as "Pending"');
      }
      return auditMap;
    } catch (e) {
      debugPrint('❌ Error fetching product EMI payment audit: $e');
      return {};
    }
  }

  // Fetch payment success data for a loan
  Future<List<Map<String, dynamic>>> getPaymentSuccessData(String loanId) async {
    final c = _client;
    if (c == null) return [];
    
    try {
      final res = await c
          .from('payments')
          .select('*')
          .eq('loan_id', loanId)
          .order('payment_date', ascending: true);
      
      final payments = (res as List).cast<Map<String, dynamic>>();
      debugPrint('✅ Fetched ${payments.length} payment records for loan: $loanId');
      return payments;
    } catch (e) {
      debugPrint('❌ Error fetching payment success data: $e');
      return [];
    }
  }
}
