import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:math';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../routes.dart';
import '../../data/supabase_service.dart';
import '../../providers/cart_provider.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  // Cart items loaded from database
  List<Map<String, dynamic>> _cartItems = [];
  bool _isLoading = true;
  final SupabaseService _supabaseService = SupabaseService();
  bool _hasLoadedOnce = false;

  @override
  void initState() {
    super.initState();
    _loadCartItems();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reload cart items when screen becomes visible (e.g., when navigating back to cart)
    // Only reload if we've already loaded once (prevents duplicate initial load)
    if (_hasLoadedOnce) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _loadCartItems();
        }
      });
    }
  }

  Future<void> _loadCartItems() async {
    setState(() {
      _isLoading = true;
    });
    
    try {
      debugPrint('🛒 [CartScreen] Loading cart items...');
      
      // First verify user ID is available
      final userId = await _supabaseService.getCurrentUserId();
      debugPrint('🛒 [CartScreen] Current user ID: $userId');
      
      if (userId == null) {
        debugPrint('❌ [CartScreen] No user ID found - user may not be logged in');
        setState(() {
          _cartItems = [];
          _isLoading = false;
          _hasLoadedOnce = true;
        });
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Please log in to view your cart'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }
      
      final cartItems = await _supabaseService.fetchUserCart();
      debugPrint('🛒 [CartScreen] Cart items loaded: ${cartItems.length} items');
      
      if (cartItems.isNotEmpty) {
        debugPrint('🛒 [CartScreen] Total cart items found: ${cartItems.length}');
        debugPrint('🛒 [CartScreen] First cart item: ${cartItems.first}');
        // Verify items have products data
        for (var i = 0; i < cartItems.length; i++) {
          final item = cartItems[i];
          final product = item['products'];
          final quantity = item['quantity'] ?? 1;
          debugPrint('🛒 [CartScreen] Cart Item #${i + 1} of ${cartItems.length}: product_id=${item['product_id']}, quantity=$quantity, has_product=${product != null}');
          if (product != null) {
            if (product is List && product.isNotEmpty) {
              final productMap = product.first as Map<String, dynamic>;
              debugPrint('🛒 [CartScreen] Cart Item #${i + 1} product name: ${productMap['name']}');
            } else if (product is Map) {
              debugPrint('🛒 [CartScreen] Cart Item #${i + 1} product name: ${product['name']}');
            }
          } else {
            debugPrint('⚠️ [CartScreen] Cart Item #${i + 1} has no product data!');
          }
        }
      } else {
        debugPrint('⚠️ [CartScreen] Cart is empty - no items found for user: $userId');
      }
      
      setState(() {
        _cartItems = cartItems;
        _isLoading = false;
        _hasLoadedOnce = true;
      });
      
      // Also update CartProvider to sync badge count
      try {
        final cartProvider = context.read<CartProvider>();
        await cartProvider.loadCartItems();
        debugPrint('✅ [CartScreen] CartProvider synced with cart items');
      } catch (e) {
        debugPrint('⚠️ [CartScreen] Error syncing CartProvider: $e');
      }
    } catch (e, stackTrace) {
      debugPrint('❌ [CartScreen] Error loading cart items: $e');
      debugPrint('❌ [CartScreen] Stack trace: $stackTrace');
      setState(() {
        _isLoading = false;
        // Keep existing cart items if any (offline mode)
        if (_cartItems.isEmpty) {
          _cartItems = [];
        }
        _hasLoadedOnce = true; // Set flag even on error to prevent infinite reloads
      });
      
      // Show error message
      if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Error loading cart: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
        ),
      );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1F1F1F),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFFFFFFFF)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Shopping Cart',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: const Color(0xFFFFFFFF),
          ),
        ),
        actions: [
          if (_cartItems.isNotEmpty)
            TextButton(
              onPressed: () {
                _clearCart();
              },
              child: Text(
                'Clear All',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: Colors.red.shade300,
                ),
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadCartItems,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _cartItems.isEmpty
                ? _buildEmptyCart()
                : _buildCartContent(),
      ),
      bottomNavigationBar: _cartItems.isNotEmpty ? _buildBottomBar() : null,
    );
  }

  Widget _buildEmptyCart() {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: Container(
        height: MediaQuery.of(context).size.height - 200,
        alignment: Alignment.center,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.shopping_cart_outlined,
              size: 80,
              color: const Color(0xFFBDBDBD),
            ),
            const SizedBox(height: 24),
            Text(
              'Your cart is empty',
              style: GoogleFonts.inter(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: const Color(0xFFFFFFFF),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Add items to your cart to get started',
              style: GoogleFonts.inter(
                fontSize: 14,
                color: const Color(0xFFBDBDBD),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD4AF37),
                foregroundColor: const Color(0xFFFFFFFF),
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                'Start Shopping',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCartContent() {
    return Column(
      children: [
        // Header with count
        Container(
          padding: const EdgeInsets.all(16),
          color: const Color(0xFF1F1F1F),
          child: Row(
            children: [
              Text(
                '${_getTotalItems()} items in cart',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFFFFFFFF),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        // Cart items
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _cartItems.length,
            itemBuilder: (context, index) {
              final item = _cartItems[index];
              return _buildCartItem(item);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCartItem(Map<String, dynamic> item) {
    // Extract product details from the nested structure
    var product = item['products'];
    
    // Handle case where products might be a list or null
    if (product is List && product.isNotEmpty) {
      product = product.first;
    }
    if (product == null || product is! Map) {
      product = {};
    }
    
    final productMap = product as Map<String, dynamic>;
    final productId = item['product_id']?.toString() ?? item['id']?.toString() ?? '';
    final quantity = item['quantity'] as int? ?? 1;
    
    // If product data is missing, still show the item with basic info
    final hasProductData = productMap.isNotEmpty && productMap.containsKey('name');
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1F1F1F),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            // Product image
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: hasProductData && productMap['image_url'] != null
                  ? Image.network(
                      productMap['image_url'].toString(),
                width: 80,
                height: 80,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  width: 80,
                  height: 80,
                  color: const Color(0xFF2F2F2F),
                  child: const Icon(Icons.image, color: Color(0xFFBDBDBD)),
                ),
                    )
                  : Container(
                      width: 80,
                      height: 80,
                      color: const Color(0xFF2F2F2F),
                      child: const Icon(Icons.image, color: Color(0xFFBDBDBD)),
              ),
            ),
            const SizedBox(width: 12),
            // Product details
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hasProductData ? (productMap['name'] ?? 'Product') : 'Product (Loading...)',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFFFFFFF),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Builder(
                    builder: (context) {
                      if (!hasProductData) {
                        return Text(
                          'Price unavailable',
                          style: GoogleFonts.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFFD4AF37),
                          ).copyWith(
                            fontFamilyFallback: const ['Noto Sans', 'Roboto', 'Arial'],
                          ),
                        );
                      }
                      
                      final price = productMap['price'] ?? 0;
                      final priceValue = (price is num) ? price.toDouble() : (double.tryParse(price.toString()) ?? 0.0);
                      final discountPerc = productMap['discount_perc'] ?? productMap['discount_percentage'] ?? 0.0;
                      final discountPercValue = (discountPerc is num) ? discountPerc.toDouble() : (double.tryParse(discountPerc.toString()) ?? 0.0);
                      final originalPrice = discountPercValue > 0 
                          ? priceValue / (1 - (discountPercValue / 100))
                          : priceValue;
                      
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                  Text(
                                '₹${_formatNumber(priceValue)}',
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFFD4AF37),
                    ).copyWith(
                      fontFamilyFallback: const ['Noto Sans', 'Roboto', 'Arial'],
                    ),
                              ),
                              if (discountPercValue > 0 && originalPrice > priceValue) ...[
                                const SizedBox(width: 8),
                                Text(
                                  '₹${_formatNumber(originalPrice)}',
                                  style: GoogleFonts.inter(
                                    fontSize: 14,
                                    color: const Color(0xFFBDBDBD),
                                    decoration: TextDecoration.lineThrough,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (discountPercValue > 0 && originalPrice > priceValue) ...[
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.green.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '${discountPercValue.toStringAsFixed(0)}% OFF',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.green.shade300,
                                ),
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                  if (hasProductData && productMap['category'] != null) ...[
                  const SizedBox(height: 4),
                  Text(
                      productMap['category'].toString(),
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: const Color(0xFFBDBDBD),
                    ),
                  ),
                  ],
                ],
              ),
            ),
            // Quantity controls and actions
            Flexible(
              flex: 2,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                // Quantity controls
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        onPressed: () => _updateQuantity(productId, quantity - 1),
                        icon: const Icon(Icons.remove, size: 18, color: Color(0xFFFFFFFF)),
                        constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                        padding: EdgeInsets.zero,
                        iconSize: 18,
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                        decoration: BoxDecoration(
                          border: Border.all(color: const Color(0xFF2F2F2F)),
                          borderRadius: BorderRadius.circular(4),
                          color: const Color(0xFF2F2F2F),
                        ),
                        child: Text(
                          '$quantity',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFFFFFFF),
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => _updateQuantity(productId, quantity + 1),
                        icon: const Icon(Icons.add, size: 18, color: Color(0xFFFFFFFF)),
                        constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                        padding: EdgeInsets.zero,
                        iconSize: 18,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                // Remove button
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: TextButton(
                    onPressed: () => _removeFromCart(productId),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      'Remove',
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        color: Colors.red.shade300,
                      ),
                    ),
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

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1F1F1F),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Total summary
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total (${_getTotalItems()} items)',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFFFFFFFF),
                ),
              ),
              Flexible(
                child: Text(
                  '₹${_formatNumber(_getTotalPrice())}',
                  style: GoogleFonts.inter(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFD4AF37),
                  ).copyWith(
                    fontFamilyFallback: const ['Noto Sans', 'Roboto', 'Arial'],
                  ),
                  overflow: TextOverflow.clip,
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Checkout button
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: () {
                _proceedToCheckout();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD4AF37),
                foregroundColor: const Color(0xFFFFFFFF),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                'Proceed to Checkout',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _updateQuantity(String productId, int newQuantity) async {
    // Optimistic update: Update local state immediately without reloading
    setState(() {
      final itemIndex = _cartItems.indexWhere((item) => 
        item['product_id']?.toString() == productId || 
        item['id']?.toString() == productId
      );
      
      if (itemIndex != -1) {
        if (newQuantity <= 0) {
          // Remove item from local state
          _cartItems.removeAt(itemIndex);
        } else {
          // Update quantity in local state
          _cartItems[itemIndex] = {
            ..._cartItems[itemIndex],
            'quantity': newQuantity,
          };
        }
      }
    });
    
    // Sync with database in the background
    try {
      // Update CartProvider to sync badge count
      final cartProvider = context.read<CartProvider>();
      if (newQuantity <= 0) {
        await _supabaseService.removeFromCart(productId);
        await cartProvider.removeFromCart(productId);
      } else {
        await _supabaseService.updateCartItemQuantity(productId, newQuantity);
        await cartProvider.updateCartQuantity(productId, newQuantity);
      }
      debugPrint('✅ Quantity updated successfully in database');
    } catch (e) {
      debugPrint('❌ Error updating quantity in database: $e');
      // Reload from database to get correct state if update failed
      final cartProvider = context.read<CartProvider>();
      await cartProvider.loadCartItems();
      await _loadCartItems();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update quantity: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  Future<void> _removeFromCart(String productId) async {
    try {
      await _supabaseService.removeFromCart(productId);
      
      // Reload cart items from database
      await _loadCartItems();
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Item removed from cart'),
          backgroundColor: Colors.red,
        ),
      );
    } catch (e) {
      debugPrint('Error removing from cart: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to remove item: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _clearCart() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1F1F1F),
          title: Text(
            'Clear Cart',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: const Color(0xFFFFFFFF),
            ),
          ),
          content: Text(
            'Are you sure you want to remove all items from your cart?',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: const Color(0xFFBDBDBD),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancel',
                style: GoogleFonts.inter(
                  color: const Color(0xFFBDBDBD),
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                try {
                  // Clear local state immediately for better UX
                  setState(() {
                    _cartItems = [];
                  });
                  
                  // Clear CartProvider state immediately
                  final cartProvider = context.read<CartProvider>();
                  cartProvider.clearCart();
                  
                  // Close dialog first
                  Navigator.pop(context);
                  
                  // Clear from database
                  await _supabaseService.clearCart();
                  
                  // Reload CartProvider to sync with database
                  await cartProvider.loadCartItems();
                  
                  // Reload local state to ensure sync
                  await _loadCartItems();
                  
                  if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Cart cleared'),
                      backgroundColor: Colors.red,
                    ),
                  );
                  }
                } catch (e) {
                  debugPrint('❌ [CartScreen] Error clearing cart: $e');
                  // Reload cart items to restore state if clear failed
                  final cartProvider = context.read<CartProvider>();
                  await cartProvider.loadCartItems();
                  await _loadCartItems();
                  
                  if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Failed to clear cart: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade600,
                foregroundColor: const Color(0xFFFFFFFF),
              ),
              child: Text('Clear All', style: GoogleFonts.inter()),
            ),
          ],
        );
      },
    );
  }

  void _proceedToCheckout() {
    if (_cartItems.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your cart is empty'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    _showPaymentOptions();
  }

  void _showPaymentOptions() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1F1F1F),
          title: Text(
            'Choose Payment Method',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: const Color(0xFFFFFFFF),
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'How would you like to pay for ${_getTotalItems()} item${_getTotalItems() > 1 ? 's' : ''}?',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: const Color(0xFFBDBDBD),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    _redirectToFinance();
                  },
                  icon: const Icon(Icons.account_balance, color: const Color(0xFFFFFFFF)),
                  label: const Text('Finance'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD4AF37),
                    foregroundColor: const Color(0xFFFFFFFF),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _redirectToPaymentGateway() {
    final totalAmount = _getTotalPrice();
    
    Navigator.pushNamed(
      context,
      '/payment/gateway',
      arguments: {
        'isCartCheckout': true,
        'cartItems': _cartItems,
        'totalAmount': totalAmount,
      },
    ).then((_) {
      // Reload cart items after purchase
      if (mounted) {
        _loadCartItems();
      }
    });
  }

  void _redirectToFinance() {
    _showCartEMIPlan();
  }

  void _showCartEMIPlan() {
    final tenures = [6, 12, 18, 24, 30, 36];
    final totalPrice = _getTotalPrice();
    // Default interest rate for cart checkout (can be made configurable)
    final interestRate = 12.0;
    
    // Downpayment options: 10% to 50%
    final downpaymentOptions = [10, 20, 30, 40, 50];
    int? selectedDownpayment = 10; // Default to 10%
    int? selectedTenure;
    
    showDialog(
      context: context,
      barrierColor: Colors.black54,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return Theme(
              data: ThemeData(
                useMaterial3: false,
                primaryColor: Colors.grey.shade600,
                colorScheme: ColorScheme.light(
                  primary: Colors.grey.shade600,
                  onPrimary: Colors.white,
                  onSurface: Colors.black87,
                  surface: Colors.white,
                ),
              ),
              child: Dialog(
                backgroundColor: Colors.transparent,
                insetPadding: const EdgeInsets.all(16),
                child: Container(
                  width: double.infinity,
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.85,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF121212),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Purple Header
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD4AF37),
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(16),
                            topRight: Radius.circular(16),
                          ),
                        ),
                        child: Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.arrow_back, color: const Color(0xFFFFFFFF)),
                              onPressed: () => Navigator.pop(context),
                            ),
                            Expanded(
                              child: Text(
                                'Select EMI Plan',
                                style: const TextStyle(
                                  fontFamily: 'SFProDisplay',
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFFFFFFFF),
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                            const SizedBox(width: 48), // Balance the back button
                          ],
                        ),
                      ),
                      // Content
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Product Info Card
                              Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1F1F1F),
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.3),
                                      blurRadius: 10,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Product Details',
                                      style: GoogleFonts.inter(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: const Color(0xFFFFFFFF),
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'Product Price:',
                                          style: GoogleFonts.inter(
                                            fontSize: 14,
                                            color: const Color(0xFFBDBDBD),
                                          ),
                                        ),
                                        Text(
                                          '₹${_formatNumber(totalPrice)}',
                                          style: GoogleFonts.inter(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            color: const Color(0xFFD4AF37),
                                          ).copyWith(
                                            fontFamilyFallback: const ['Noto Sans', 'Roboto', 'Arial'],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'Interest rate:',
                                          style: GoogleFonts.inter(
                                            fontSize: 14,
                                            color: const Color(0xFFBDBDBD),
                                          ),
                                        ),
                                        Text(
                                          '${interestRate}% p.a.',
                                          style: GoogleFonts.inter(
                                            fontSize: 14,
                                            color: const Color(0xFFBDBDBD),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 20),
                              // Downpayment Selection
                              Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1F1F1F),
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.3),
                                      blurRadius: 10,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Downpayment',
                                      style: GoogleFonts.inter(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: const Color(0xFFFFFFFF),
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    DropdownButtonFormField<int>(
                                      value: selectedDownpayment,
                                      decoration: InputDecoration(
                                        labelText: 'Select Downpayment Percentage',
                                        labelStyle: const TextStyle(color: Color(0xFFBDBDBD)),
                                        prefixIcon: const Icon(Icons.percent, color: Color(0xFFBDBDBD)),
                                        fillColor: const Color(0xFF2F2F2F),
                                        filled: true,
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: const BorderSide(color: Color(0xFFD4AF37), width: 2),
                                        ),
                                      ),
                                      dropdownColor: const Color(0xFF1F1F1F),
                                      style: const TextStyle(color: Color(0xFFFFFFFF)),
                                      selectedItemBuilder: (BuildContext context) {
                                        return downpaymentOptions.map((percentage) {
                                          final downpaymentAmount = (totalPrice * percentage / 100);
                                          return Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                '$percentage%',
                                                style: GoogleFonts.inter(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w500,
                                                  color: const Color(0xFFFFFFFF),
                                                ),
                                              ),
                                              const SizedBox(width: 16),
                                              Text(
                                                '₹${_formatNumber(downpaymentAmount)}',
                                                style: GoogleFonts.inter(
                                                  fontSize: 14,
                                                  color: const Color(0xFFBDBDBD),
                                                ).copyWith(
                                                  fontFamilyFallback: const ['Noto Sans', 'Roboto', 'Arial'],
                                                ),
                                              ),
                                            ],
                                          );
                                        }).toList();
                                      },
                                      items: downpaymentOptions.map((percentage) {
                                        final downpaymentAmount = (totalPrice * percentage / 100);
                                        return DropdownMenuItem<int>(
                                          value: percentage,
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  '$percentage%',
                                                  style: GoogleFonts.inter(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w500,
                                                    color: const Color(0xFFFFFFFF),
                                                  ),
                                                  overflow: TextOverflow.ellipsis,
                                                  maxLines: 1,
                                                ),
                                              ),
                                              const Spacer(),
                                              Flexible(
                                                child: Text(
                                                  '₹${_formatNumber(downpaymentAmount)}',
                                                  style: GoogleFonts.inter(
                                                    fontSize: 14,
                                                    color: const Color(0xFFBDBDBD),
                                                  ).copyWith(
                                                    fontFamilyFallback: const ['Noto Sans', 'Roboto', 'Arial'],
                                                  ),
                                                  overflow: TextOverflow.ellipsis,
                                                  maxLines: 1,
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      }).toList(),
                                      onChanged: (value) {
                                        setState(() {
                                          selectedDownpayment = value;
                                          selectedTenure = null; // Reset selected tenure when downpayment changes
                                        });
                                      },
                                    ),
                                    if (selectedDownpayment != null) ...[
                                      const SizedBox(height: 16),
                                      Builder(
                                        builder: (context) {
                                          final downpaymentAmount = selectedDownpayment != null 
                                              ? (totalPrice * selectedDownpayment! / 100)
                                              : 0.0;
                                          final remainingAmount = totalPrice - downpaymentAmount;
                                          
                                          return Container(
                                            padding: const EdgeInsets.all(16),
                                            decoration: BoxDecoration(
                                              color: Colors.green.withOpacity(0.2),
                                              borderRadius: BorderRadius.circular(12),
                                              border: Border.all(color: Colors.green.withOpacity(0.5)),
                                            ),
                                            child: Column(
                                              children: [
                                                Row(
                                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                  children: [
                                                    Flexible(
                                                      child: Text(
                                                        'Downpayment:',
                                                        style: GoogleFonts.inter(
                                                          fontSize: 14,
                                                          color: Colors.green.shade300,
                                                        ),
                                                        overflow: TextOverflow.ellipsis,
                                                      ),
                                                    ),
                                                    Text(
                                                      '₹${NumberFormat('#,##,###').format(downpaymentAmount.round())}',
                                                      style: GoogleFonts.inter(
                                                        fontSize: 16,
                                                        fontWeight: FontWeight.w600,
                                                        color: Colors.green.shade300,
                                                      ).copyWith(
                                                        fontFamilyFallback: const ['Noto Sans', 'Roboto', 'Arial'],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 12),
                                                Row(
                                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                  children: [
                                                    Flexible(
                                                      child: Text(
                                                        'EMI Amount:',
                                                        style: GoogleFonts.inter(
                                                          fontSize: 14,
                                                          color: Colors.green.shade300,
                                                        ),
                                                        overflow: TextOverflow.ellipsis,
                                                      ),
                                                    ),
                                                    Text(
                                                      '₹${NumberFormat('#,##,###').format(remainingAmount.round())}',
                                                      style: GoogleFonts.inter(
                                                        fontSize: 16,
                                                        fontWeight: FontWeight.w600,
                                                        color: Colors.green.shade300,
                                                      ).copyWith(
                                                        fontFamilyFallback: const ['Noto Sans', 'Roboto', 'Arial'],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 20),
                              // Loan Details
                              Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1F1F1F),
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.3),
                                      blurRadius: 10,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Loan Details',
                                      style: GoogleFonts.inter(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: const Color(0xFFFFFFFF),
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    DropdownButtonFormField<int>(
                                      value: selectedTenure,
                                      decoration: InputDecoration(
                                        labelText: 'Tenure (Months)',
                                        labelStyle: const TextStyle(color: Color(0xFFBDBDBD)),
                                        prefixIcon: const Icon(Icons.calendar_today, color: Color(0xFFBDBDBD)),
                                        fillColor: const Color(0xFF2F2F2F),
                                        filled: true,
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: const BorderSide(color: Color(0xFFD4AF37), width: 2),
                                        ),
                                      ),
                                      dropdownColor: const Color(0xFF1F1F1F),
                                      style: const TextStyle(color: Color(0xFFFFFFFF)),
                                      menuMaxHeight: 300,
                                      items: tenures.map((int tenure) {
                                        return DropdownMenuItem<int>(
                                          value: tenure,
                                          child: Text('$tenure months', style: const TextStyle(color: Color(0xFFFFFFFF))),
                                        );
                                      }).toList(),
                                      onChanged: (value) {
                                        setState(() {
                                          selectedTenure = value;
                                        });
                                      },
                                    ),
                                    if (selectedTenure != null) ...[
                                      const SizedBox(height: 20),
                                      Builder(
                                        builder: (context) {
                                          final downpaymentAmount = selectedDownpayment != null 
                                              ? (totalPrice * selectedDownpayment! / 100)
                                              : 0.0;
                                          final principalAmount = totalPrice - downpaymentAmount;
                                          
                                          final selectedEMI = _calculateEMI(principalAmount, selectedTenure!, interestRate, isFinalCalculation: true);
                                          
                                          final totalEMIAmount = selectedEMI * selectedTenure!;
                                          final interestAmount = totalEMIAmount - principalAmount;
                                          final totalAmount = principalAmount + interestAmount;
                                          
                                          return Container(
                                            padding: const EdgeInsets.all(16),
                                            decoration: BoxDecoration(
                                              color: Colors.green.withOpacity(0.2),
                                              borderRadius: BorderRadius.circular(12),
                                              border: Border.all(color: Colors.green.withOpacity(0.5)),
                                            ),
                                            child: Column(
                                              children: [
                                                Row(
                                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                  children: [
                                                    Text(
                                                      'Monthly EMI',
                                                      style: GoogleFonts.inter(
                                                        fontSize: 14,
                                                        color: Colors.green.shade300,
                                                      ),
                                                    ),
                                                    Text(
                                                      '₹${NumberFormat('#,##,###').format(selectedEMI.round())}',
                                                      style: GoogleFonts.inter(
                                                        fontSize: 16,
                                                        fontWeight: FontWeight.w600,
                                                        color: Colors.green.shade300,
                                                      ).copyWith(
                                                        fontFamilyFallback: const ['Noto Sans', 'Roboto', 'Arial'],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 12),
                                                Row(
                                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                  children: [
                                                    Text(
                                                      'Interest Amount',
                                                      style: GoogleFonts.inter(
                                                        fontSize: 14,
                                                        color: Colors.green.shade300,
                                                      ),
                                                    ),
                                                    Text(
                                                      '₹${NumberFormat('#,##,###').format(interestAmount.round())}',
                                                      style: GoogleFonts.inter(
                                                        fontSize: 16,
                                                        fontWeight: FontWeight.w600,
                                                        color: Colors.green.shade300,
                                                      ).copyWith(
                                                        fontFamilyFallback: const ['Noto Sans', 'Roboto', 'Arial'],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 12),
                                                Divider(color: Colors.green.shade300),
                                                const SizedBox(height: 8),
                                                Row(
                                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                  children: [
                                                    Text(
                                                      'Total Amount',
                                                      style: GoogleFonts.inter(
                                                        fontSize: 16,
                                                        fontWeight: FontWeight.bold,
                                                        color: Colors.green.shade300,
                                                      ),
                                                    ),
                                                    Text(
                                                      '₹${NumberFormat('#,##,###').format(totalAmount.round())}',
                                                      style: GoogleFonts.inter(
                                                        fontSize: 18,
                                                        fontWeight: FontWeight.bold,
                                                        color: Colors.green.shade300,
                                                      ).copyWith(
                                                        fontFamilyFallback: const ['Noto Sans', 'Roboto', 'Arial'],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Action Buttons
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1F1F1F),
                          borderRadius: const BorderRadius.only(
                            bottomLeft: Radius.circular(16),
                            bottomRight: Radius.circular(16),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.3),
                              blurRadius: 10,
                              offset: const Offset(0, -2),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => Navigator.pop(context),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                  side: const BorderSide(color: Color(0xFF2F2F2F)),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: Text(
                                  'Cancel',
                                  style: GoogleFonts.inter(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFFFFFFFF),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: ElevatedButton(
                                onPressed: selectedTenure != null ? () {
                                  final downpaymentAmount = selectedDownpayment != null 
                                      ? (totalPrice * selectedDownpayment! / 100)
                                      : 0.0;
                                  final principalAmount = totalPrice - downpaymentAmount;
                                  
                                  final selectedEMI = _calculateEMI(principalAmount, selectedTenure!, interestRate, isFinalCalculation: true);
                                  
                                  final totalEMIAmount = selectedEMI * selectedTenure!;
                                  final interestAmount = totalEMIAmount - principalAmount;
                                  final totalAmount = principalAmount + interestAmount;
                                  
                                  Navigator.pop(context);
                                  _redirectToLoanApplication(selectedTenure!, selectedDownpayment, downpaymentAmount, principalAmount, totalAmount, interestRate, selectedEMI);
                                } : null,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFD4AF37),
                                  foregroundColor: const Color(0xFFFFFFFF),
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: Text(
                                  'Continue',
                                  style: GoogleFonts.inter(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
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
          },
        );
      },
    );
  }

  void _redirectToLoanApplication(int tenure, int? downpaymentPercentage, double downpaymentAmount, double principalAmount, double totalAmount, double interestRate, double calculatedEMI) {
    final totalPrice = _getTotalPrice();
    
    // Get merchant ID and first product details from first cart item
    String? merchantId;
    String? firstProductName;
    String? firstProductImageUrl;
    String? firstProductId;
    String? firstProductCategory;
    
    if (_cartItems.isNotEmpty) {
      final firstItem = _cartItems.first;
      var product = firstItem['products'];
      if (product is List && product.isNotEmpty) {
        product = product.first;
      }
      if (product is Map) {
        final productMap = product as Map<String, dynamic>;
        merchantId = productMap['merchant_id']?.toString();
        firstProductName = productMap['name']?.toString();
        firstProductImageUrl = productMap['image_url']?.toString() ?? productMap['image']?.toString();
        firstProductId = productMap['id']?.toString();
        firstProductCategory = productMap['category']?.toString();
      }
    }
    
    // Build product name: if single item, use product name; if multiple, use "X items: Product1, Product2..."
    String productName;
    if (_cartItems.length == 1) {
      productName = firstProductName ?? 'Product';
    } else {
      // For multiple items, show first product name with count
      final itemCount = _getTotalItems();
      productName = firstProductName ?? 'Products';
      if (itemCount > 1) {
        productName = '$productName + ${itemCount - 1} more';
      }
    }
    
    Navigator.pushNamed(
      context,
      '/loan/application',
      arguments: {
        'loanType': 'General',
        'applicationType': 'user_application',
        'isCartCheckout': true,
        'isProductPurchase': true, // Mark as product purchase to save to product_loans table
        'cartItems': _cartItems,
        'productPrice': totalPrice,
        'productName': productName, // Use actual product name instead of generic text
        'productImageUrl': firstProductImageUrl ?? '', // Pass first product's image
        'productCategory': firstProductCategory ?? 'Cart Purchase', // Use actual category
        'productId': firstProductId, // Pass first product's ID for image fetching
        'merchantId': merchantId, // Pass merchant ID if available
        'tenure': tenure,
        'downpaymentPercentage': downpaymentPercentage ?? 10,
        'downpaymentAmount': downpaymentAmount,
        'principalAmount': principalAmount,
        'totalAmount': totalAmount,
        'interestRate': interestRate,
        'calculatedEMI': calculatedEMI,
        'preFilled': true,
      },
    ).then((result) {
      // If user clicked back from loan application, show EMI plan modal again immediately
      if (result != null && result is Map && result['showEMIPlan'] == true) {
        // Show the EMI plan selection modal immediately after navigation completes
        // Use microtask to ensure it runs in the next event loop cycle, avoiding any flash
        Future.microtask(() {
          if (mounted) {
            _showCartEMIPlan();
          }
        });
      }
    });
  }

  /// Calculate EMI using the standard formula:
  /// E = P ⋅ r ⋅ ( (1 + r)^n / ( (1 + r)^n - 1 ) )
  double _calculateEMI(double principal, int tenureMonths, double annualRate, {bool isFinalCalculation = false}) {
    if (principal <= 0 || tenureMonths <= 0 || annualRate <= 0) return 0;
    
    final r = annualRate / 12 / 100;
    final onePlusRToN = pow(1 + r, tenureMonths);
    final emi = principal * r * (onePlusRToN / (onePlusRToN - 1));
    
    return emi;
  }

  int _getTotalItems() {
    return _cartItems.fold(0, (sum, item) => sum + (item['quantity'] as int? ?? 1));
  }

  double _getTotalPrice() {
    return _cartItems.fold(0.0, (sum, item) {
      var product = item['products'];
      if (product is List && product.isNotEmpty) {
        product = product.first;
      }
      if (product is! Map) {
        product = {};
      }
      final productMap = product as Map<String, dynamic>;
      final price = (productMap['price'] as num?)?.toDouble() ?? 0.0;
      final quantity = item['quantity'] as int? ?? 1;
      return sum + (price * quantity);
    });
  }

  String _formatNumber(dynamic value) {
    if (value == null) return '0';
    final num = double.tryParse(value.toString()) ?? 0;
    final numberStr = num.toStringAsFixed(0);
    
    // Indian numbering system: comma after first 3 digits from right, then every 2 digits
    if (numberStr.length <= 3) {
      return numberStr;
    }
    
    // Reverse the string to work from right to left
    final reversed = numberStr.split('').reversed.join();
    final parts = <String>[];
    
    // Take first 3 digits from right
    if (reversed.length >= 3) {
      parts.add(reversed.substring(0, 3));
      // Then take every 2 digits
      for (int i = 3; i < reversed.length; i += 2) {
        final end = (i + 2 < reversed.length) ? i + 2 : reversed.length;
        parts.add(reversed.substring(i, end));
      }
    } else {
      return numberStr;
    }
    
    // Reverse each part and then reverse the parts list, join with commas
    final formattedParts = parts.map((part) => part.split('').reversed.join()).toList();
    return formattedParts.reversed.join(',');
  }
}
