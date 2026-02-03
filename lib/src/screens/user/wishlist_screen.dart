import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../routes.dart';
import '../../data/supabase_service.dart';

class WishlistScreen extends StatefulWidget {
  const WishlistScreen({super.key});

  @override
  State<WishlistScreen> createState() => _WishlistScreenState();
}

class _WishlistScreenState extends State<WishlistScreen> {
  // Wishlist items - starts empty, only populated when user adds items
  List<Map<String, dynamic>> _wishlistItems = [];
  List<Map<String, dynamic>> _filteredWishlistItems = [];
  Function(String)? _onRemoveFromWishlist;
  Function(Map<String, dynamic>)? _onAddToCart;
  VoidCallback? _onClearWishlist;
  final SupabaseService _supabaseService = SupabaseService();
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();
  bool _isSearchMode = false;

  @override
  void initState() {
    super.initState();
    _loadWishlistFromSupabase();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final query = _searchController.text.toLowerCase().trim();
    if (query.isEmpty) {
      setState(() {
        _filteredWishlistItems = List.from(_wishlistItems);
      });
    } else {
      setState(() {
        _filteredWishlistItems = _wishlistItems.where((item) {
          final name = (item['name'] ?? '').toString().toLowerCase();
          final category = (item['category'] ?? '').toString().toLowerCase();
          final price = (item['price'] ?? '').toString().toLowerCase();
          return name.contains(query) || 
                 category.contains(query) || 
                 price.contains(query);
        }).toList();
      });
    }
  }
  
  Future<void> _loadWishlistFromSupabase() async {
    setState(() {
      _isLoading = true;
    });
    
    try {
      final wishlistData = await _supabaseService.fetchUserWishlist();
      debugPrint('📦 Loaded ${wishlistData.length} wishlist items from Supabase');
      
      // Convert wishlist data to product format
      // The wishlist table has product_name, product_price, product_image_url directly
      final products = wishlistData.map((item) {
        return {
          'id': item['product_id']?.toString() ?? '',
          'name': item['product_name'] ?? '',
          'price': item['product_price'] ?? 0,
          'image_url': item['product_image_url'] ?? '',
          'category': '', // Not stored in wishlist table
        };
      }).toList();
      
      if (mounted) {
        setState(() {
          _wishlistItems = products;
          _filteredWishlistItems = List.from(products);
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Error loading wishlist from Supabase: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  void didUpdateWidget(WishlistScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Refresh data when widget updates
    _refreshWishlistData();
  }

  void _refreshWishlistData() {
    final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    if (args != null) {
      setState(() {
        _wishlistItems = List<Map<String, dynamic>>.from(args['wishlistItems'] ?? []);
        _filteredWishlistItems = List.from(_wishlistItems);
        _onRemoveFromWishlist = args['onRemoveFromWishlist'];
        _onAddToCart = args['onAddToCart'];
        _onClearWishlist = args['onClearWishlist'];
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Get arguments passed from home screen (for callbacks)
    final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    
    if (args != null) {
      setState(() {
        _onRemoveFromWishlist = args['onRemoveFromWishlist'];
        _onAddToCart = args['onAddToCart'];
        _onClearWishlist = args['onClearWishlist'];
      });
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
        title: _isSearchMode
            ? TextField(
                controller: _searchController,
                autofocus: true,
                style: GoogleFonts.inter(
                  fontSize: 16,
                  color: const Color(0xFFFFFFFF),
                ),
                decoration: InputDecoration(
                  hintText: 'Search wishlist...',
                  hintStyle: GoogleFonts.inter(
                    color: const Color(0xFFBDBDBD),
                  ),
                  border: InputBorder.none,
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.clear, color: Color(0xFFFFFFFF)),
                    onPressed: () {
                      setState(() {
                        _searchController.clear();
                        _isSearchMode = false;
                      });
                    },
                  ),
                ),
              )
            : Text(
                'My Wishlist',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFFFFFFFF),
                ),
              ),
        actions: [
          if (!_isSearchMode)
            IconButton(
              icon: const Icon(Icons.search, color: Color(0xFFFFFFFF)),
              onPressed: () {
                setState(() {
                  _isSearchMode = true;
                });
              },
            )
          else
            IconButton(
              icon: const Icon(Icons.close, color: Color(0xFFFFFFFF)),
              onPressed: () {
                setState(() {
                  _searchController.clear();
                  _isSearchMode = false;
                });
              },
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _wishlistItems.isEmpty
              ? _buildEmptyWishlist()
              : _buildWishlistContent(),
    );
  }

  Widget _buildEmptyWishlist() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.favorite_border,
            size: 80,
            color: const Color(0xFFBDBDBD),
          ),
          const SizedBox(height: 24),
          Text(
            'Your wishlist is empty',
            style: GoogleFonts.inter(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: const Color(0xFFFFFFFF), // White text
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Add items you love to your wishlist',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: const Color(0xFFBDBDBD), // Light grey text
            ),
            textAlign: TextAlign.center,
          ),
          // Debug information
          if (_wishlistItems.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(8),
              margin: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: Colors.orange.shade100,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange.shade300),
              ),
              child: Column(
                children: [
                  Text(
                    'DEBUG: Found ${_wishlistItems.length} items but screen shows empty',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.orange.shade800,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Items: ${_wishlistItems.map((item) => item['name']).join(', ')}',
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      color: Colors.orange.shade700,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 32),
          ElevatedButton(
            onPressed: () {
              Navigator.pushNamedAndRemoveUntil(
                context,
                Routes.userHome,
                (route) => false,
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFD4AF37), // Gold accent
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
    );
  }

  Widget _buildWishlistContent() {
    return Column(
      children: [
        // Header with count
        Container(
          padding: const EdgeInsets.all(16),
          color: const Color(0xFF1F1F1F), // Card background - dark theme
          child: Row(
            children: [
              Text(
                _isSearchMode && _searchController.text.isNotEmpty
                    ? '${_filteredWishlistItems.length} results found'
                    : '${_wishlistItems.length} items in wishlist',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFFFFFFFF), // White text
                ),
              ),
              const Spacer(),
              if (!_isSearchMode || _searchController.text.isEmpty)
                TextButton(
                  onPressed: () {
                    _clearWishlist();
                  },
                  child: Text(
                    'Clear All',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: Colors.red.shade300, // Lighter red for dark theme
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        // Wishlist items
        Expanded(
          child: _filteredWishlistItems.isEmpty && _searchController.text.isNotEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.search_off,
                        size: 64,
                        color: const Color(0xFFBDBDBD),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No results found',
                        style: GoogleFonts.inter(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFFFFFFF), // White text
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Try searching with different keywords',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: const Color(0xFFBDBDBD), // Light grey text
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _filteredWishlistItems.length,
                  itemBuilder: (context, index) {
                    final item = _filteredWishlistItems[index];
                    return _buildWishlistItem(item);
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildWishlistItem(Map<String, dynamic> item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1F1F1F), // Card background - dark theme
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
              child: Image.network(
                item['image_url'] ?? '',
                width: 80,
                height: 80,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  width: 80,
                  height: 80,
                  color: const Color(0xFF1F1F1F),
                  child: const Icon(Icons.image, color: Color(0xFFBDBDBD)),
                ),
              ),
            ),
            const SizedBox(width: 12),
            // Product details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item['name'] ?? '',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFFFFFFF), // White text
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  // Price - ensure full amount is visible
                  Text(
                    '₹${_formatNumber(item['price'])}',
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFFD4AF37), // Gold accent
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item['category'] ?? '',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: const Color(0xFFBDBDBD), // Light grey text
                    ),
                  ),
                ],
              ),
            ),
            // Action buttons
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  onPressed: () => _removeFromWishlist(item['id']),
                  icon: const Icon(Icons.favorite, color: Colors.red),
                  tooltip: 'Remove from wishlist',
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: () => _addToCart(item),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD4AF37), // Gold accent
                    foregroundColor: const Color(0xFFFFFFFF),
                    minimumSize: const Size(70, 28),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  child: Text(
                    'Add to Cart',
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _removeFromWishlist(String productId) async {
    try {
      // Remove from Supabase
      await _supabaseService.removeFromWishlist(productId);
      
      // Update local state
      setState(() {
        _wishlistItems.removeWhere((item) => item['id'] == productId);
        _filteredWishlistItems.removeWhere((item) => item['id'] == productId);
      });
      
      // Call the callback to update home screen state
      _onRemoveFromWishlist?.call(productId);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Removed from wishlist'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      debugPrint('❌ Error removing from wishlist: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error removing from wishlist: $e'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  }

  void _addToCart(Map<String, dynamic> product) {
    // Call the callback to update home screen state
    _onAddToCart?.call(product);
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${product['name']} added to cart'),
        backgroundColor: Colors.green,
        action: SnackBarAction(
          label: 'View Cart',
          textColor: const Color(0xFFFFFFFF),
          onPressed: () {
            Navigator.pushNamed(context, Routes.cart);
          },
        ),
      ),
    );
  }

  void _clearWishlist() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
            'Clear Wishlist',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          content: Text(
            'Are you sure you want to remove all items from your wishlist?',
            style: GoogleFonts.inter(fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel', style: GoogleFonts.inter()),
            ),
            ElevatedButton(
              onPressed: () async {
                try {
                  // Clear from Supabase
                  await _supabaseService.clearWishlist();
                  
                  // Update local state
                  setState(() {
                    _wishlistItems.clear();
                    _filteredWishlistItems.clear();
                  });
                  
                  // Call the callback to update home screen state
                  _onClearWishlist?.call();
                  
                  if (mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Wishlist cleared'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                } catch (e) {
                  debugPrint('❌ Error clearing wishlist: $e');
                  if (mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Error clearing wishlist: $e'),
                        backgroundColor: Colors.orange,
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
