import 'package:flutter/material.dart';
import '../data/supabase_service.dart';

class CartProvider extends ChangeNotifier {
  final SupabaseService _supabaseService = SupabaseService();
  List<Map<String, dynamic>> _cartItems = [];
  bool _isLoading = false;

  List<Map<String, dynamic>> get cartItems => _cartItems;
  bool get isLoading => _isLoading;

  int get cartItemCount {
    return _cartItems.fold(0, (sum, item) {
      final quantity = item['quantity'] as int? ?? 1;
      return sum + quantity;
    });
  }

  Future<void> loadCartItems() async {
    _isLoading = true;
    notifyListeners();

    try {
      debugPrint('🛒 [CartProvider] Loading cart items for current user...');
      final cartItems = await _supabaseService.fetchUserCart();
      
      // Transform cart items to include product details
      _cartItems = cartItems.map((item) {
        final product = item['products'] as Map<String, dynamic>? ?? {};
        return {
          'id': item['product_id'],
          'name': product['name'] ?? 'Unknown Product',
          'price': product['price'] ?? 0,
          'image_url': product['image_url'],
          'quantity': item['quantity'] ?? 1,
          'created_at': item['created_at'],
        };
      }).toList();
      
      debugPrint('🛒 [CartProvider] Loaded ${_cartItems.length} cart items from database');
      debugPrint('🛒 [CartProvider] Cart count: $cartItemCount');
    } catch (e) {
      debugPrint('❌ [CartProvider] Error loading cart items: $e');
      // If network error, keep existing cart items or initialize empty list
      if (_cartItems.isEmpty) {
        _cartItems = [];
      }
      debugPrint('🛒 [CartProvider] Using offline cart with ${_cartItems.length} items');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> addToCart(Map<String, dynamic> product) async {
    debugPrint('🛒 [CartProvider] Adding product to cart: ${product['name']} (ID: ${product['id']})');
    
    // Get quantity from product, default to 1 if not specified
    final quantity = product['quantity'] as int? ?? 1;
    debugPrint('🛒 [CartProvider] Adding quantity: $quantity');
    
    // Try to sync with database first
    try {
      debugPrint('🛒 [CartProvider] Attempting to add to cart in database...');
      debugPrint('🛒 [CartProvider] Product ID: ${product['id']}, Type: ${product['id'].runtimeType}');
      await _supabaseService.addToCart(product['id'], quantity);
      debugPrint('✅ [CartProvider] Product synced to database successfully');
      
      // Reload cart from database to ensure consistency
      await loadCartItems();
      debugPrint('🛒 [CartProvider] Cart reloaded after add. Count: $cartItemCount');
    } catch (e, stackTrace) {
      debugPrint('❌ [CartProvider] Error syncing to database: $e');
      debugPrint('❌ [CartProvider] Error type: ${e.runtimeType}');
      debugPrint('❌ [CartProvider] Stack trace: $stackTrace');
      
      // Don't add to local state as fallback - show error to user instead
      // This ensures users know when cart operations fail
      rethrow; // Let the caller handle the error
    }
  }

  Future<void> removeFromCart(String productId) async {
    try {
      await _supabaseService.removeFromCart(productId);
      // Reload cart items from database
      await loadCartItems();
      debugPrint('🛒 [CartProvider] Removed item from cart. Cart count: $cartItemCount');
    } catch (e) {
      debugPrint('Error removing from cart: $e');
      // Remove from local state as fallback
      _cartItems.removeWhere((item) => item['id'] == productId);
      notifyListeners();
    }
  }

  Future<void> updateCartQuantity(String productId, int quantity) async {
    try {
      if (quantity <= 0) {
        await _supabaseService.removeFromCart(productId);
      } else {
        await _supabaseService.updateCartItemQuantity(productId, quantity);
      }
      // Reload cart items from database
      await loadCartItems();
      debugPrint('🛒 [CartProvider] Updated cart quantity. Cart count: $cartItemCount');
    } catch (e) {
      debugPrint('Error updating cart quantity: $e');
      // Update local state as fallback
      final index = _cartItems.indexWhere((item) => item['id'] == productId);
      if (index != -1) {
        if (quantity <= 0) {
          _cartItems.removeAt(index);
        } else {
          _cartItems[index]['quantity'] = quantity;
        }
      }
      notifyListeners();
    }
  }

  void clearCart() {
    _cartItems.clear();
    notifyListeners();
  }

  // Method to refresh cart when user logs in or switches
  Future<void> refreshCart() async {
    debugPrint('🛒 [CartProvider] Refreshing cart for user switch/login');
    await loadCartItems();
  }
}

