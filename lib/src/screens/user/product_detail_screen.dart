import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:math';
import 'dart:io';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import '../../routes.dart';
import '../../app_state.dart';
import '../../data/supabase_service.dart';
import '../../providers/cart_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/location_service.dart';
import 'location_selection_screen.dart';
import 'shipping_details_screen.dart';
import 'product_image_viewer_screen.dart';

class ProductDetailScreen extends StatefulWidget {
  final Map<String, dynamic> product;
  
  const ProductDetailScreen({
    super.key,
    required this.product,
  });

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  int _selectedQuantity = 1;
  bool _isWishlisted = false;
  int _currentImageIndex = 0;
  Timer? _wishlistSyncTimer;
  
  // Product data and callback functions from home screen
  Map<String, dynamic>? _product;
  Function(Map<String, dynamic>)? _onAddToCart;
  Function(String)? _onToggleWishlist;
  Function(String)? _isInWishlist;
  
  // Related products
  List<Map<String, dynamic>> _relatedProducts = [];
  bool _isLoadingRelated = false;
  final SupabaseService _supabaseService = SupabaseService();
  
  // User location
  String _deliveryAddress = 'Select location';
  final LocationService _locationService = LocationService();

  bool _hasLoadedOnce = false;
  
  // Merchant website URL
  String? _merchantWebsiteUrl;
  bool _isLoadingMerchantUrl = false;
  
  // Metal pricing cache
  Map<String, Map<String, double>>? _metalPricing;
  bool _isLoadingMetalPricing = false;
  
  // Merchant Plan
  String? _merchantPlan;
  
  @override
  void initState() {
    super.initState();
    // Initialize product from widget if available
    _product = widget.product;
    
    // Fetch complete product data from Supabase to ensure all fields (including making_charge) are loaded
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _product != null) {
        _fetchCompleteProductData();
        _checkWishlistStatusFromSupabase();
        _fetchMetalPricing(); // Fetch metal pricing from Supabase
      }
    });
  }
  
  /// Fetch metal pricing from Supabase
  /// [forceRefresh] - if true, bypasses cache and fetches fresh data
  Future<void> _fetchMetalPricing({bool forceRefresh = false}) async {
    if (_isLoadingMetalPricing && !forceRefresh) return;
    
    setState(() {
      _isLoadingMetalPricing = true;
    });
    
    try {
      // Force refresh to get latest rates from database
      final pricing = await _supabaseService.fetchMetalPricing(forceRefresh: forceRefresh);
      if (mounted) {
        setState(() {
          _metalPricing = pricing;
          _isLoadingMetalPricing = false;
        });
        debugPrint('✅ Metal pricing loaded: ${pricing.length} metal types (${forceRefresh ? "fresh" : "cached"})');
        
        // Debug: Print all available rates
        pricing.forEach((metalType, purities) {
          debugPrint('   $metalType: ${purities.length} purities');
          purities.forEach((purity, rate) {
            debugPrint('      $purity → ₹$rate/gram');
          });
        });
      }
    } catch (e) {
      debugPrint('⚠️ Error fetching metal pricing: $e');
      if (mounted) {
        setState(() {
          _isLoadingMetalPricing = false;
        });
      }
    }
  }
  
  /// Fetch complete product data from Supabase to ensure all fields are loaded
  Future<void> _fetchCompleteProductData() async {
    final product = _product ?? widget.product;
    final productId = product['id']?.toString();
    
    if (productId == null || productId.isEmpty) return;
    
    try {
      final client = Supabase.instance.client;
      if (client == null) return;
      
      // Fetch product directly from Supabase with all fields
      final res = await client
          .from('products')
          .select('*')
          .eq('id', productId)
          .maybeSingle();
      
      if (res != null && mounted) {
        setState(() {
          _product = res as Map<String, dynamic>;
        });
        debugPrint('✅ Fetched complete product data from Supabase');
        debugPrint('   Product ID: ${_product?['id']}');
        debugPrint('   Product Name: ${_product?['name']}');
        debugPrint('   Price: ${_product?['price']}');
        debugPrint('   Weight: ${_product?['weight']}');
        debugPrint('   Purity: ${_product?['purity']}');
        debugPrint('   Metal Type: ${_product?['metal_type']}');
        debugPrint('   Discount %: ${_product?['discount_perc'] ?? _product?['discount_percentage'] ?? _product?['discount_percent']}');
        debugPrint('   Making Charge Fields:');
        debugPrint('      making_charge: ${_product?['making_charge']} (type: ${_product?['making_charge']?.runtimeType})');
        debugPrint('      making_charges: ${_product?['making_charges']} (type: ${_product?['making_charges']?.runtimeType})');
        debugPrint('      manufacturing_charge: ${_product?['manufacturing_charge']} (type: ${_product?['manufacturing_charge']?.runtimeType})');
        debugPrint('      making_charge_amount: ${_product?['making_charge_amount']} (type: ${_product?['making_charge_amount']?.runtimeType})');
        debugPrint('      making_charge_perc: ${_product?['making_charge_perc']} (type: ${_product?['making_charge_perc']?.runtimeType})');
        debugPrint('      making_charge_percentage: ${_product?['making_charge_percentage']} (type: ${_product?['making_charge_percentage']?.runtimeType})');
        debugPrint('      making_charge_percent: ${_product?['making_charge_percent']} (type: ${_product?['making_charge_percent']?.runtimeType})');
        debugPrint('      making_charge_pct: ${_product?['making_charge_pct']} (type: ${_product?['making_charge_pct']?.runtimeType})');
        debugPrint('   Stone Value: ${_product?['stone_value'] ?? _product?['gemstone_value']}');
        
        // Log all product fields for debugging
        debugPrint('   All product fields: ${_product?.keys.toList()}');

        // Fetch Merchant Plan
        final merchantId = _product?['merchant_id']?.toString();
        if (merchantId != null) {
          final plan = await _supabaseService.fetchMerchantPlan(merchantId);
          if (mounted) {
            setState(() {
              _merchantPlan = plan;
            });
            debugPrint('✅ Merchant Plan: $_merchantPlan');
          }
        }
      }
    } catch (e) {
      debugPrint('⚠️ Error fetching complete product data: $e');
    }
  }
  
  @override
  void dispose() {
    _wishlistSyncTimer?.cancel();
    super.dispose();
  }
  
  Future<void> _checkWishlistStatusFromSupabase() async {
    try {
      final product = _product ?? widget.product;
      final productId = product['id']?.toString() ?? '';
      
      if (productId.isEmpty) {
        debugPrint('⚠️ Product ID is empty, cannot check wishlist status');
        return;
      }
      
      debugPrint('🔍 Checking wishlist status from Supabase for product: $productId');
      final wishlistData = await _supabaseService.fetchUserWishlist();
      debugPrint('📦 Fetched ${wishlistData.length} wishlist items from Supabase');
      
      final isInWishlist = wishlistData.any((item) {
        final itemProductId = item['product_id']?.toString() ?? '';
        // Compare both as strings, and also try UUID comparison if needed
        final matches = itemProductId.toLowerCase().trim() == productId.toLowerCase().trim();
        if (matches) {
          debugPrint('✅ Found product $productId in wishlist (matched with: $itemProductId)');
        }
        return matches;
      });
      
      // If no match found, log all product IDs for debugging
      if (!isInWishlist && wishlistData.isNotEmpty) {
        debugPrint('⚠️ Product $productId not found in wishlist. Wishlist contains:');
        for (var item in wishlistData) {
          final itemProductId = item['product_id']?.toString() ?? 'null';
          debugPrint('   - product_id: $itemProductId (type: ${item['product_id'].runtimeType})');
        }
      }
      
      debugPrint('✅ Wishlist status from Supabase: $isInWishlist (for product: $productId)');
      debugPrint('   Current _isWishlisted state: $_isWishlisted');
      
      // Always update state if it's different
      if (_isWishlisted != isInWishlist) {
        if (mounted) {
          setState(() {
            _isWishlisted = isInWishlist;
          });
          debugPrint('✅ Updated _isWishlisted to: $isInWishlist (state changed)');
        } else {
          // Even if not mounted, update the state variable for when it becomes mounted
          _isWishlisted = isInWishlist;
          debugPrint('⚠️ Not mounted, but updated _isWishlisted to: $isInWishlist');
        }
      } else {
        debugPrint('ℹ️ Wishlist state unchanged: $_isWishlisted');
      }
    } catch (e, stackTrace) {
      debugPrint('❌ Error checking wishlist status: $e');
      debugPrint('📋 Stack trace: $stackTrace');
      // Don't reset state on error - keep current state
    }
  }
  
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Get arguments passed from home screen
    final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    
    if (args != null) {
      _product = args['product'] as Map<String, dynamic>?;
      _onAddToCart = args['onAddToCart'];
      _onToggleWishlist = args['onToggleWishlist'];
      _isInWishlist = args['isInWishlist'];
      
      // ALWAYS check from Supabase first - this is the source of truth
      // This ensures the wishlist state persists correctly when navigating back
      // Check immediately and also schedule a check after a short delay to ensure it completes
      if (_product != null) {
        _checkWishlistStatusFromSupabase();
        
        // Also check again after a short delay to ensure async operation completes
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (mounted) {
            await Future.delayed(const Duration(milliseconds: 300));
            if (mounted) {
              _checkWishlistStatusFromSupabase();
            }
          }
        });
      }
      
      // Also sync with home screen state as a fallback (but Supabase is primary)
      if (_product != null && _isInWishlist != null) {
        final productId = _product!['id']?.toString() ?? '';
        if (productId.isNotEmpty) {
          final isInWishlistFromHome = _isInWishlist!(productId);
          // Only update if Supabase check hasn't run yet or if there's a mismatch
          // The Supabase check will override this if needed
          WidgetsBinding.instance.addPostFrameCallback((_) async {
            if (mounted) {
              // Wait a bit for Supabase check to complete, then sync with home screen
              await Future.delayed(const Duration(milliseconds: 100));
              if (mounted && _isWishlisted != isInWishlistFromHome) {
                // Only update if Supabase check didn't already set it
                // This is just a fallback for faster initial display
                setState(() {
                  _isWishlisted = isInWishlistFromHome;
                });
                debugPrint('🔄 Product detail: Synced wishlist from home screen (fallback): $isInWishlistFromHome');
              }
            }
          });
        }
      }
      
      // Start periodic sync with home screen wishlist state
      // This ensures product detail screen updates when home screen wishlist changes
      _startWishlistSyncTimer();
    }
    
    // Load related products (only once to avoid duplicate loads)
    if (!_hasLoadedOnce) {
      _loadRelatedProducts();
      _loadMerchantDetails();
      _hasLoadedOnce = true;
    }
    
    // Always reload location when screen becomes visible (e.g., returning from location selection)
    // This ensures the address updates when user sets a new default address
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadUserLocation();
      }
    });
  }
  
  void _startWishlistSyncTimer() {
    // Cancel existing timer if any
    _wishlistSyncTimer?.cancel();
    
    // Check wishlist state from Supabase periodically to ensure accuracy
    // This ensures the state persists correctly even if home screen state is stale
    _wishlistSyncTimer = Timer.periodic(const Duration(milliseconds: 2000), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      
      // Always check from Supabase - this is the source of truth
      _checkWishlistStatusFromSupabase();
    });
  }
  
  // Merchant details
  Map<String, dynamic>? _merchantDetails;
  bool _isLoadingMerchantDetails = false;

  Future<void> _loadMerchantDetails() async {
    try {
      final product = _product ?? widget.product;
      final merchantId = product['merchant_id']?.toString();
      
      if (merchantId == null || merchantId.isEmpty) {
        debugPrint('⚠️ No merchant_id found in product');
        if (mounted) {
          setState(() {
            _isLoadingMerchantUrl = false;
            _isLoadingMerchantDetails = false;
          });
        }
        return;
      }
      
      if (mounted) {
        setState(() {
          _isLoadingMerchantUrl = true;
          _isLoadingMerchantDetails = true;
        });
      }
      
      debugPrint('🔍 Loading merchant details for merchant_id: $merchantId');
      final merchantDetails = await _supabaseService.getMerchantDetails(merchantId);
      
      if (merchantDetails != null && mounted) {
        // Store full merchant details
        _merchantDetails = merchantDetails;
        
        // Check for website_url in merchant details (try multiple field names)
        final websiteUrl = merchantDetails['website_url']?.toString() ?? 
                          merchantDetails['websiteUrl']?.toString() ??
                          merchantDetails['website']?.toString();
        
        debugPrint('   Found website_url: $websiteUrl');
        
        if (websiteUrl != null && websiteUrl.isNotEmpty && websiteUrl.trim().isNotEmpty) {
          // Ensure URL has protocol
          String finalUrl = websiteUrl.trim();
          if (!finalUrl.startsWith('http://') && !finalUrl.startsWith('https://')) {
            finalUrl = 'https://$finalUrl';
          }
          
          // Validate URL format
          try {
            final uri = Uri.parse(finalUrl);
            if (uri.hasScheme && uri.hasAuthority) {
              setState(() {
                _merchantWebsiteUrl = finalUrl;
                _isLoadingMerchantUrl = false;
                _isLoadingMerchantDetails = false;
              });
              
              debugPrint('✅ Loaded merchant website URL: $finalUrl');
            } else {
              debugPrint('⚠️ Invalid URL format: $finalUrl');
              setState(() {
                _merchantWebsiteUrl = null;
                _isLoadingMerchantUrl = false;
                _isLoadingMerchantDetails = false;
              });
            }
          } catch (e) {
            debugPrint('⚠️ Error parsing URL: $e');
            setState(() {
              _merchantWebsiteUrl = null;
              _isLoadingMerchantUrl = false;
              _isLoadingMerchantDetails = false;
            });
          }
        } else {
          setState(() {
            _merchantWebsiteUrl = null;
            _isLoadingMerchantUrl = false;
            _isLoadingMerchantDetails = false;
          });
          debugPrint('⚠️ No website URL found for merchant: $merchantId');
        }
      } else if (mounted) {
        setState(() {
          _merchantWebsiteUrl = null;
          _isLoadingMerchantUrl = false;
          _isLoadingMerchantDetails = false;
        });
        debugPrint('⚠️ Merchant details not found for merchant_id: $merchantId');
      }
    } catch (e) {
      debugPrint('❌ Error loading merchant details: $e');
      debugPrint('   Error stack: ${StackTrace.current}');
      if (mounted) {
        setState(() {
          _merchantWebsiteUrl = null;
          _isLoadingMerchantUrl = false;
          _isLoadingMerchantDetails = false;
        });
      }
    }
  }
  
  Future<void> _openMerchantWebsite() async {
    if (_merchantWebsiteUrl == null || _merchantWebsiteUrl!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Website URL not available for this merchant'),
          backgroundColor: Colors.orange,
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }
    
    try {
      final uri = Uri.parse(_merchantWebsiteUrl!);
      
      // Try to launch URL with platform default mode (works best on mobile)
      if (await canLaunchUrl(uri)) {
        await launchUrl(
          uri,
          mode: LaunchMode.platformDefault, // Works on both mobile and web
        );
        debugPrint('✅ Opened merchant website: $_merchantWebsiteUrl');
      } else {
        // If canLaunchUrl returns false, try launching anyway (sometimes it still works)
        try {
          await launchUrl(
            uri,
            mode: LaunchMode.platformDefault,
          );
          debugPrint('✅ Opened merchant website (fallback): $_merchantWebsiteUrl');
        } catch (fallbackError) {
          throw Exception('Could not launch URL: $fallbackError');
        }
      }
    } catch (e) {
      debugPrint('❌ Error opening merchant website: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open website: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }
  
  Future<void> _loadUserLocation() async {
    try {
      final defaultAddress = await _locationService.getDefaultAddress();
      if (defaultAddress != null && mounted) {
        final line1 = defaultAddress['line1'] ?? '';
        final city = defaultAddress['city'] ?? '';
        final pinCode = defaultAddress['pin_code'] ?? '';
        final state = defaultAddress['state'] ?? '';
        
        // Build address string
        final addressParts = <String>[];
        if (line1.isNotEmpty) {
          addressParts.add(line1);
        }
        if (city.isNotEmpty) {
          addressParts.add(city);
        }
        if (pinCode.isNotEmpty) {
          addressParts.add(pinCode);
        }
        if (state.isNotEmpty && !addressParts.contains(state)) {
          addressParts.add(state);
        }
        
        final addressString = addressParts.isNotEmpty 
            ? addressParts.join(' - ')
            : 'Select location';
        
        setState(() {
          _deliveryAddress = addressString;
        });
      } else if (mounted) {
        setState(() {
          _deliveryAddress = 'Select location';
        });
      }
    } catch (e) {
      debugPrint('Error loading user location: $e');
      if (mounted) {
        setState(() {
          _deliveryAddress = 'Select location';
        });
      }
    }
  }
  
  Future<void> _loadRelatedProducts() async {
    final product = _product ?? widget.product;
    final productId = product['id']?.toString() ?? '';
    final category = (product['category'] ?? '').toString().toLowerCase();
    final metalType = (product['metal_type'] ?? '').toString().toLowerCase();
    
    if (productId.isEmpty) return;
    
    setState(() {
      _isLoadingRelated = true;
    });
    
    try {
      // Fetch all active products
      final allProducts = await _supabaseService.fetchActiveProducts();
      
      // Filter related products (same category or metal type, excluding current product)
      final related = allProducts.where((p) {
        final pId = p['id']?.toString() ?? '';
        if (pId == productId) return false;
        
        final pCategory = (p['category'] ?? '').toString().toLowerCase();
        final pMetalType = (p['metal_type'] ?? '').toString().toLowerCase();
        
        // Match by category or metal type
        return (category.isNotEmpty && pCategory.contains(category)) ||
               (metalType.isNotEmpty && pMetalType.contains(metalType)) ||
               (category.isNotEmpty && pCategory == category) ||
               (metalType.isNotEmpty && pMetalType == metalType);
      }).take(6).toList(); // Limit to 6 products
      
      if (mounted) {
        setState(() {
          _relatedProducts = related;
          _isLoadingRelated = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading related products: $e');
      if (mounted) {
        setState(() {
          _isLoadingRelated = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final product = _product ?? widget.product;
    final price = product['price'] ?? 0;
    final priceValue = (price is num) ? price.toDouble() : (double.tryParse(price.toString()) ?? 0.0);
    final totalPrice = priceValue * _selectedQuantity;
    final baseFormattedPrice = '₹${_formatNumber(priceValue)}'; // Unit price (doesn't change with quantity)
    final formattedPrice = '₹${_formatNumber(totalPrice)}'; // Total price (changes with quantity)
    final imageUrl = product['image_url'] ?? product['image'];
    
    // Note: Wishlist state is now managed by Supabase checks in didChangeDependencies and timer
    // This ensures the state persists correctly when navigating between screens
    // The Supabase database is the source of truth, not the home screen's cached state
    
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
          'Product Details',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: const Color(0xFFFFFFFF),
          ),
        ),
        actions: [
          Builder(
            builder: (context) {
              // Debug: Log the current wishlist state
              debugPrint('🎨 Building wishlist icon - _isWishlisted: $_isWishlisted');
              return IconButton(
                icon: Icon(
                  _isWishlisted ? Icons.favorite : Icons.favorite_border,
                  color: _isWishlisted ? Colors.red : const Color(0xFFBDBDBD),
                ),
            onPressed: () async {
              final product = _product ?? widget.product;
              final productId = product['id']?.toString() ?? '';
              
              if (productId.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Error: Product ID not found'),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }
              
              try {
                // Get the new state (opposite of current)
                final newWishlistState = !_isWishlisted;
                
                // Update local state immediately for better UX
                setState(() {
                  _isWishlisted = newWishlistState;
                });
                
                // Save to Supabase database
                if (newWishlistState) {
                  final productName = product['name']?.toString();
                  final productPrice = product['price'];
                  final productImageUrl = product['image_url']?.toString() ?? product['image']?.toString();
                  await _supabaseService.addToWishlist(
                    productId,
                    productName: productName,
                    productPrice: productPrice,
                    productImageUrl: productImageUrl,
                  );
                } else {
                  await _supabaseService.removeFromWishlist(productId);
                }
                
                // Call the callback to update home screen state IMMEDIATELY
                // This ensures home screen updates right away
                if (_onToggleWishlist != null) {
                  debugPrint('🔄 Product detail: Calling home screen callback for product: $productId');
                  _onToggleWishlist!(productId);
                  debugPrint('🔄 Product detail: Callback called, home screen should update immediately');
                }
                
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        newWishlistState ? 'Added to wishlist' : 'Removed from wishlist',
                      ),
                      backgroundColor: newWishlistState ? Colors.green : Colors.red,
                    ),
                  );
                }
              } catch (e) {
                debugPrint('❌ Error toggling wishlist: $e');
                // Revert local state on error
                setState(() {
                  _isWishlisted = !_isWishlisted;
                });
                
                // Re-check from Supabase to get correct state
                _checkWishlistStatusFromSupabase();
                
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error updating wishlist: $e'),
                      backgroundColor: Colors.orange,
                    ),
                  );
                }
              }
            },
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.share, color: Color(0xFFBDBDBD)),
            onPressed: () {
              _showShareOptions();
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildProductImages(imageUrl),
            _buildProductInfo(product, baseFormattedPrice),
            _buildSpecifications(product),
            _buildPriceBreakup(product),
            _buildMerchantDetails(),
            _buildDeliveryInfo(),
            _buildOffers(),
            _buildQuantitySelector(),
            _buildActionButtons(),
            _buildProductDescription(product),
            _buildRelatedProducts(),
            const SizedBox(height: 100), // Space for bottom buttons
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomBar(formattedPrice),
    );
  }

  Widget _buildProductImages(String? imageUrl) {
    final product = _product ?? widget.product;
    final productName = product['name'] ?? 'Product';
    
    // Get all image URLs if available (for carousel)
    List<String>? imageUrls;
    if (product['image_urls'] != null && product['image_urls'] is List) {
      imageUrls = (product['image_urls'] as List).map((e) => e.toString()).toList();
    } else if (imageUrl != null && imageUrl.isNotEmpty) {
      imageUrls = [imageUrl];
    }
    
    return Container(
      height: 300,
      color: const Color(0xFF1F1F1F), // Card background - dark theme
      child: Stack(
        children: [
          // Main product image - make it clickable
          if (imageUrl != null && imageUrl.isNotEmpty)
            Positioned.fill(
              child: InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ProductImageViewerScreen(
                        imageUrl: imageUrl!,
                        productName: productName,
                        imageUrls: imageUrls,
                        initialIndex: _currentImageIndex,
                      ),
                    ),
                  );
                },
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      color: const Color(0xFF1F1F1F),
                      child: const Center(
                        child: Icon(
                          Icons.inventory_2,
                          size: 80,
                          color: Color(0xFFBDBDBD),
                        ),
                      ),
                    );
                  },
                ),
              ),
            )
          else
            Container(
              color: const Color(0xFF1F1F1F),
              child: const Center(
                child: Icon(
                  Icons.inventory_2,
                  size: 80,
                  color: Color(0xFFBDBDBD),
                ),
              ),
            ),
          
          // Zoom icon overlay
          if (imageUrl != null && imageUrl.isNotEmpty)
            Positioned(
              top: 16,
              right: 16,
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.5),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.zoom_in,
                  color: const Color(0xFFFFFFFF),
                  size: 20,
                ),
              ),
            ),
          
          // Image indicators
          Positioned(
            bottom: 16,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                imageUrls != null ? imageUrls.length : 3, 
                (index) {
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: index == _currentImageIndex 
                          ? Colors.white 
                          : Colors.white.withOpacity(0.5),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductInfo(Map<String, dynamic> product, String formattedPrice) {
    return Container(
      padding: const EdgeInsets.all(16),
      color: const Color(0xFF1F1F1F), // Card background - dark theme
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Store name - clickable link to merchant website
          GestureDetector(
            onTap: () {
              if (_merchantWebsiteUrl != null && _merchantWebsiteUrl!.isNotEmpty) {
                _openMerchantWebsite();
              } else if (!_isLoadingMerchantUrl) {
                // If URL is not loaded yet, try loading it first
                _loadMerchantDetails().then((_) {
                  if (_merchantWebsiteUrl != null && _merchantWebsiteUrl!.isNotEmpty) {
                    _openMerchantWebsite();
                  } else {
                    // Show message that website is not available
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Website URL not available for ${product['merchant_name'] ?? 'this merchant'}'),
                        backgroundColor: Colors.orange,
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  }
                });
              }
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Visit the ${product['merchant_name'] ?? 'Jewellery'} Store',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: const Color(0xFFD4AF37), // Always gold to indicate it's clickable
                    decoration: TextDecoration.underline,
                    decorationColor: const Color(0xFFD4AF37),
                  ),
                ),
                if (_isLoadingMerchantUrl)
                  Padding(
                    padding: const EdgeInsets.only(left: 8.0),
                    child: SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFD4AF37)), // Gold accent
                      ),
                    ),
                  ),
                if (!_isLoadingMerchantUrl)
                  Padding(
                    padding: const EdgeInsets.only(left: 4.0),
                    child: Icon(
                      Icons.open_in_new,
                      size: 14,
                      color: const Color(0xFFD4AF37), // Gold accent
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          
          // Product title
          Text(
            product['name'] ?? 'Product',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: const Color(0xFFFFFFFF), // White text
            ),
          ),
          const SizedBox(height: 8),
          
          // Rating and reviews
          Row(
            children: [
              Row(
                children: List.generate(5, (index) {
                  return Icon(
                    index < 4 ? Icons.star : Icons.star_border,
                    size: 16,
                    color: Colors.amber,
                  );
                }),
              ),
              const SizedBox(width: 8),
              Text(
                '4.2',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFFFFFFFF), // White text
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '(1,234 reviews)',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: const Color(0xFFBDBDBD), // Light grey text
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          
          // Best seller badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.red.withOpacity(0.2), // Dark theme compatible
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Colors.red.withOpacity(0.5)),
            ),
            child: Text(
              '#1 Best Seller in ${product['category'] ?? 'Jewellery'}',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.red.shade300, // Lighter red for dark theme
              ),
            ),
          ),
          const SizedBox(height: 8),
          
          // Price with discount display (matching product card style)
          Builder(
            builder: (context) {
              final price = product['price'] ?? 0;
              final priceValue = (price is num) ? price.toDouble() : (double.tryParse(price.toString()) ?? 0.0);
              final discountPerc = product['discount_perc'] ?? product['discount_percentage'] ?? product['discount_percent'] ?? 0.0;
              final discountPercValue = (discountPerc is num) ? discountPerc.toDouble() : (double.tryParse(discountPerc.toString()) ?? 0.0);
              
              // Calculate original price and savings
              final originalPrice = discountPercValue > 0 
                  ? priceValue / (1 - (discountPercValue / 100))
                  : priceValue;
              final savings = discountPercValue > 0 && originalPrice > priceValue 
                  ? (originalPrice - priceValue) * _selectedQuantity
                  : 0.0;
              
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Original price with strikethrough and savings (if discount exists)
                  if (discountPercValue > 0 && originalPrice > priceValue) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          '₹${_formatNumber(originalPrice * _selectedQuantity)}',
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.normal,
                            color: const Color(0xFFBDBDBD),
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.green.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: Colors.green.withOpacity(0.5)),
                          ),
                          child: Text(
                            'Save ₹${_formatNumber(savings)}',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.green.shade400,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                  ],
                  // Discounted price (prominently displayed)
          Text(
            formattedPrice,
            style: GoogleFonts.inter(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: const Color(0xFFD4AF37), // Gold accent
            ),
                  ),
                  // Discount percentage badge (if discount exists)
                  if (discountPercValue > 0 && originalPrice > priceValue) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: Colors.red.withOpacity(0.5)),
                      ),
                      child: Text(
                        '${discountPercValue.toStringAsFixed(0)}% OFF',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.red.shade300,
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 4),
          
          // Stock status with quantity
          _buildStockStatus(),
        ],
      ),
    );
  }

  Widget _buildDeliveryInfo() {
    final product = _product ?? widget.product;
    
    return Container(
      padding: const EdgeInsets.all(16),
      color: const Color(0xFF1F1F1F), // Card background - dark theme
      margin: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.check_circle,
                size: 16,
                color: Colors.green,
              ),
              const SizedBox(width: 8),
              Text(
                'FREE delivery unlocked',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.green,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'on eligible items worth ₹2,000 in cart. Continue shopping.',
            style: GoogleFonts.inter(
              fontSize: 12,
              color: const Color(0xFFBDBDBD), // Light grey text
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Total: ₹${_formatNumber(_getTotalPrice(product))}',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: const Color(0xFFFFFFFF), // White text
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'FREE delivery ${_getDeliveryDate(2)}.',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: const Color(0xFFBDBDBD), // Light grey text
            ),
          ),
          const SizedBox(height: 4),
          InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const ShippingDetailsScreen(),
                ),
              );
            },
            child: Text(
              'Details',
              style: GoogleFonts.inter(
                fontSize: 14,
                color: const Color(0xFFD4AF37), // Gold accent
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Or Prime members get FREE delivery ${_getDeliveryDate(1)}.',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: const Color(0xFFBDBDBD), // Light grey text
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Join Prime',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: const Color(0xFFD4AF37), // Gold accent
            ),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: () async {
              // Navigate to location selection screen
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const LocationSelectionScreen(),
                ),
              );
              
              // Reload address when returning from location selection
              // Result will be an address object if user selected an address
              if (mounted) {
                _loadUserLocation();
              }
            },
            child: Row(
              children: [
                Icon(
                  Icons.location_on,
                  size: 16,
                  color: const Color(0xFFD4AF37), // Gold accent
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Deliver to $_deliveryAddress',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: const Color(0xFFD4AF37), // Gold accent
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios,
                  size: 12,
                  color: const Color(0xFFD4AF37), // Gold accent
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOffers() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      color: const Color(0xFF1F1F1F), // Card background - dark theme
      margin: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.max,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.2), // Dark theme compatible
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Colors.green.withOpacity(0.5)),
            ),
            child: Text(
              'Upto ₹500 cashback',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.green.shade300, // Lighter green for dark theme
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '₹50 per unit on buying 2+',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: const Color(0xFFBDBDBD), // Light grey text
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Earn 💎 150 worth ₹15 on this item',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: const Color(0xFFBDBDBD), // Light grey text
            ),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.2), // Dark theme compatible
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Colors.green.withOpacity(0.5)),
            ),
            child: Text(
              'Offer valid until ${_getOfferEndDate()}',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.green.shade300, // Lighter green for dark theme
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuantitySelector() {
    return Container(
      padding: const EdgeInsets.all(16),
      color: const Color(0xFF1F1F1F), // Card background - dark theme
      margin: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Text(
            'Quantity:',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: const Color(0xFFFFFFFF), // White text
            ),
          ),
          const SizedBox(width: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFF2F2F2F)), // Subtle border
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                IconButton(
                  onPressed: _selectedQuantity > 1 
                      ? () => setState(() => _selectedQuantity--)
                      : null,
                  icon: const Icon(Icons.remove, size: 20, color: Color(0xFFFFFFFF)),
                ),
                Text(
                  '$_selectedQuantity',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFFFFFFF), // White text
                  ),
                ),
                IconButton(
                  onPressed: () {
                    final product = _product ?? widget.product;
                    final stockQty = _getStockQuantity(product);
                    if (_selectedQuantity < stockQty) {
                      setState(() => _selectedQuantity++);
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Only $stockQty items available in stock'),
                          backgroundColor: const Color(0xFFD4AF37), // Gold accent
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.add, size: 20, color: Color(0xFFFFFFFF)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons() {
    final product = _product ?? widget.product;
    final stockQty = _getStockQuantity(product);
    final isOutOfStock = stockQty <= 0;
    
    // Check for premium plans (growth_60 or growth_90)
    final isPremiumPlan = _merchantPlan != null && 
                          (_merchantPlan == 'growth_60' || 
                           _merchantPlan == 'growth_90');

    return Container(
      padding: const EdgeInsets.all(16),
      color: const Color(0xFF1F1F1F), // Card background - dark theme
      margin: const EdgeInsets.only(top: 4),
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: isOutOfStock ? null : () {
                _addToCart();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: isOutOfStock ? const Color(0xFF2F2F2F) : const Color(0xFFD4AF37), // Gold accent
                foregroundColor: isOutOfStock ? const Color(0xFFBDBDBD) : const Color(0xFFFFFFFF),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                isOutOfStock ? 'Out of Stock' : 'Add to Cart',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: isOutOfStock ? null : () {
                _showPaymentOptions();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: isOutOfStock ? const Color(0xFF2F2F2F) : const Color(0xFFD4AF37), // Gold accent
                foregroundColor: isOutOfStock ? const Color(0xFFBDBDBD) : const Color(0xFFFFFFFF),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                isOutOfStock ? 'Out of Stock' : 'Buy Now',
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

  Widget _buildProductDescription(Map<String, dynamic> product) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      color: const Color(0xFF1F1F1F), // Card background - dark theme
      margin: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.max,
        children: [
          Text(
            'Product Description',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: const Color(0xFFFFFFFF), // White text
            ),
          ),
          const SizedBox(height: 12),
          Text(
            product['description'] ?? 'Beautiful jewellery piece crafted with precision and care. Perfect for special occasions and everyday wear.',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: const Color(0xFFBDBDBD), // Light grey text
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSpecifications(Map<String, dynamic> product) {
    return Container(
      padding: const EdgeInsets.all(16),
      color: const Color(0xFF1F1F1F), // Card background - dark theme
      margin: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Specifications',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: const Color(0xFFFFFFFF), // White text
            ),
          ),
          const SizedBox(height: 12),
          _buildSpecRow('Category', (product['category'] ?? 'Jewellery').toString()),
          _buildSpecRow('Metal Type', (product['metal_type'] ?? product['material'] ?? 'Gold').toString()),
          _buildSpecRow('Weight', _getSpecValue(product['weight'], '5.2 grams')),
          _buildSpecRow('Dimensions', (product['dimensions'] ?? '2.5 x 1.8 cm').toString()),
          _buildSpecRow('Origin', (product['origin'] ?? 'India').toString()),
        ],
      ),
    );
  }

  String _getSpecValue(dynamic value, String defaultValue) {
    if (value == null) return defaultValue;
    // Handle int, double, and String types
    if (value is int) {
      return '$value grams';
    } else if (value is double) {
      return '$value grams';
    } else if (value is String) {
      return value.isEmpty ? defaultValue : value;
    }
    return value.toString();
  }

  Widget _buildPriceBreakup(Map<String, dynamic> product) {
    // Get product details
    final weight = product['weight'] ?? 0.0;
    final weightValue = (weight is num) ? weight.toDouble() : (double.tryParse(weight.toString()) ?? 0.0);
    final material = product['material']?.toString().toLowerCase() ?? product['metal_type']?.toString().toLowerCase() ?? 'gold';
    
    // Get purity - handle different formats
    String purity = product['purity']?.toString() ?? product['karat']?.toString() ?? '22K';
    
    // Check if this is silver (silver uses fineness like 925, 900, not karats)
    final isSilver = material.contains('silver');
    
    // Parse purity number
    double? purityNum = double.tryParse(purity);
    
    // For silver: keep fineness values as-is (925, 900, 923, etc.)
    // For gold: normalize karat/percentage values
    if (isSilver && purityNum != null) {
      // Silver fineness is typically 800-999 (e.g., 925, 900, 923)
      // Keep the numeric value as-is for silver
      if (purityNum >= 800 && purityNum <= 999) {
        // This is a silver fineness value, keep it as numeric string
        purity = purityNum.toInt().toString(); // e.g., "925", "900"
      } else if (purityNum > 100 && purityNum <= 1000) {
        // Might be stored incorrectly, but keep as fineness
        purity = purityNum.toInt().toString();
      }
    } else if (!isSilver && purityNum != null) {
      // For gold: normalize karat/percentage values
      // If it's a large number (like 900), divide by 10 to get percentage
      if (purityNum > 100 && purityNum <= 1000) {
        purity = (purityNum / 10).toString();
        purityNum = double.tryParse(purity); // Re-parse after normalization
      } else if (purityNum > 1000) {
        // If it's very large, might be stored as 9000 for 90.00, divide by 100
        purity = (purityNum / 100).toString();
        purityNum = double.tryParse(purity); // Re-parse after normalization
      }
    }
    
    // Normalize purity based on metal type
    String normalizedPurity = purity;
    if (!isSilver && purityNum != null) {
      if (purityNum >= 99.0) normalizedPurity = '24K';
      else if (purityNum >= 95.0) normalizedPurity = '23K';
      else if (purityNum >= 91.0) normalizedPurity = '22K';
      else if (purityNum >= 87.0) normalizedPurity = '21K';
      else if (purityNum >= 83.0) normalizedPurity = '20K';
      else if (purityNum >= 79.0) normalizedPurity = '19K';
      else if (purityNum >= 75.0) normalizedPurity = '18K';
      else if (purityNum >= 58.0) normalizedPurity = '14K';
      else if (purityNum >= 41.0) normalizedPurity = '10K';
      else if (purityNum >= 37.0) normalizedPurity = '9K';
    }

    // Ensure metal pricing is loaded
    if (_metalPricing == null || _metalPricing!.isEmpty) {
      _fetchMetalPricing(forceRefresh: true);
    }
    
    // 1. Metal Rate Logic: Product-specific rate > Supabase rate
    double ratePerGram;
    if (product['metal_rate'] != null) {
      final productRate = product['metal_rate'];
      ratePerGram = (productRate is num) ? productRate.toDouble() : (double.tryParse(productRate.toString()) ?? 0.0);
      debugPrint('✅ Using Product-specific metal rate: ₹$ratePerGram');
    } else {
      ratePerGram = _getRatePerGram(normalizedPurity);
      debugPrint('✅ Using Supabase system metal rate: ₹$ratePerGram');
    }

    final goldValue = weightValue > 0 ? ratePerGram * weightValue : 0.0;
    
    // 2. Stone Value
    final gemstone = product['gemstone']?.toString() ?? '';
    final stoneWeight = product['stone_weight'] ?? product['gemstone_weight'] ?? 0.0;
    final stoneWeightValue = (stoneWeight is num) ? stoneWeight.toDouble() : (double.tryParse(stoneWeight.toString()) ?? 0.0);
    final stoneCount = product['stone_count'] ?? product['gemstone_count'] ?? 1;
    final stoneCountValue = (stoneCount is num) ? stoneCount.toInt() : (int.tryParse(stoneCount.toString()) ?? 1);
    
    final stoneValueFromDB = product['stone_value'] ?? product['gemstone_value'] ?? 0.0;
    final stoneValue = (stoneValueFromDB is num) ? stoneValueFromDB.toDouble() : (double.tryParse(stoneValueFromDB.toString()) ?? 0.0);

    // 3. Other Charges
    // Fetch 'other_charges' from product
    final otherChargesRaw = product['other_charges'];
    double otherCharges = 0.0;
    if (otherChargesRaw != null) {
      otherCharges = (otherChargesRaw is num) ? otherChargesRaw.toDouble() : (double.tryParse(otherChargesRaw.toString()) ?? 0.0);
      debugPrint('✅ Using Other Charges from DB: ₹$otherCharges');
    }

    // 4. Making Charges Logic
    final makingCharge = product['making_charge'] ?? 
                        product['making_charges'] ?? 
                        product['manufacturing_charge'] ?? 
                        product['making_charge_amount'];
    
    double? makingChargeValue;
    if (makingCharge != null) {
      makingChargeValue = (makingCharge is num) ? makingCharge.toDouble() : (double.tryParse(makingCharge.toString()));
    }

    final makingChargePerc = product['making_charge_perc'] ?? 
                             product['making_charge_percentage'] ?? 
                             product['making_charge_percent'] ??
                             product['making_charge_pct'];
    
    double? makingChargePercValue;
    if (makingChargePerc != null) {
      makingChargePercValue = (makingChargePerc is num) ? makingChargePerc.toDouble() : (double.tryParse(makingChargePerc.toString()));
    }

    // Get discount info
    final discountPerc = product['discount_perc'] ?? product['discount_percentage'] ?? product['discount_percent'] ?? 0.0;
    final discountPercValue = (discountPerc is num) ? discountPerc.toDouble() : (double.tryParse(discountPerc.toString()) ?? 0.0);

    // Get DB price for backward compatibility calculation
    final dbPrice = product['price'] ?? 0;
    final dbPriceValue = (dbPrice is num) ? dbPrice.toDouble() : (double.tryParse(dbPrice.toString()) ?? 0.0);

    double makingChargesAmount = 0.0;
    if (makingChargeValue != null && makingChargeValue > 0) {
      makingChargesAmount = makingChargeValue;
    } else if (makingChargePercValue != null && makingChargePercValue > 0 && goldValue > 0) {
      makingChargesAmount = goldValue * (makingChargePercValue / 100);
    } else if (dbPriceValue > 0) {
      // Backward calculation fallback if no explicit making charges
      final priceBeforeGst = dbPriceValue / 1.03;
      final targetSubtotal = discountPercValue > 0 
          ? priceBeforeGst / (1 - discountPercValue / 100)
          : priceBeforeGst;
      final calculatedMC = targetSubtotal - goldValue - stoneValue - otherCharges;
      makingChargesAmount = calculatedMC > 0 ? calculatedMC : (goldValue * 0.12);
    } else {
      makingChargesAmount = goldValue * 0.12;
    }
    
    // --- Final Calculation & Discount Distribution ---
    // Calculate raw subtotal BEFORE discount
    final subtotal = goldValue + makingChargesAmount + stoneValue + otherCharges;
    
    // Calculate Total Discount Amount
    double totalDiscountAmount = 0.0;
    if (discountPercValue > 0) {
       totalDiscountAmount = subtotal * (discountPercValue / 100);
    }

    // Distribute discount proportionally to components
    // componentDiscount = (componentValue / subtotal) * totalDiscountAmount
    
    double goldDiscount = 0.0;
    double stoneDiscount = 0.0;
    double mcDiscount = 0.0;
    double otherDiscount = 0.0;
    
    if (subtotal > 0 && totalDiscountAmount > 0) {
      goldDiscount = (goldValue / subtotal) * totalDiscountAmount;
      stoneDiscount = (stoneValue / subtotal) * totalDiscountAmount;
      mcDiscount = (makingChargesAmount / subtotal) * totalDiscountAmount;
      otherDiscount = (otherCharges / subtotal) * totalDiscountAmount;
    }

    final goldFinal = goldValue - goldDiscount;
    final stoneFinal = stoneValue - stoneDiscount;
    final mcFinal = makingChargesAmount - mcDiscount;
    final otherFinal = otherCharges - otherDiscount;
    
    // Recalculate everything based on final component values to avoid rounding drifts
    final priceAfterDiscount = goldFinal + stoneFinal + mcFinal + otherFinal;
    final gstAmount = priceAfterDiscount * 0.03;
    final finalPrice = priceAfterDiscount + gstAmount;
    
    // Also calculate GST on original subtotals for display
    final gstOnOriginal = subtotal * 0.03;

    final stoneDisplay = gemstone.isNotEmpty ? gemstone : '';

    return _buildPriceBreakupTable(
      purity: normalizedPurity,
      material: material,
      weightValue: weightValue,
      ratePerGram: ratePerGram,
      
      goldValue: goldValue,
      goldDiscount: goldDiscount,
      goldFinal: goldFinal,
      
      makingChargesAmount: makingChargesAmount,
      mcDiscount: mcDiscount,
      mcFinal: mcFinal,
      
      stoneDisplay: stoneDisplay,
      stoneWeight: stoneWeightValue,
      stoneCount: stoneCountValue,
      stoneValue: stoneValue,
      stoneDiscount: stoneDiscount,
      stoneFinal: stoneFinal,
      
      otherCharges: otherCharges,
      otherDiscount: otherDiscount,
      otherFinal: otherFinal,
      
      subtotal: subtotal,
      discountAmount: totalDiscountAmount,
      priceAfterDiscount: priceAfterDiscount,
      gstAmount: gstAmount,
      gstOnOriginal: gstOnOriginal,
      finalPrice: finalPrice,
    );
  }

  Widget _buildPriceBreakupTable({
    required String purity,
    required String material,
    required double weightValue,
    required double ratePerGram,
    
    required double goldValue,
    required double goldDiscount,
    required double goldFinal,
    
    required double makingChargesAmount,
    required double mcDiscount,
    required double mcFinal,
    
    required String stoneDisplay,
    required double stoneWeight,
    required int stoneCount,
    required double stoneValue,
    required double stoneDiscount,
    required double stoneFinal,
    
    required double otherCharges,
    required double otherDiscount,
    required double otherFinal,
    
    required double subtotal,
    required double discountAmount,
    required double priceAfterDiscount,
    required double gstAmount,
    required double gstOnOriginal,
    required double finalPrice,
  }) {
    
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.all(16),
      color: const Color(0xFF1F1F1F),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Price Breakup',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: const Color(0xFFFFFFFF),
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Table(
              border: TableBorder.all(
                color: const Color(0xFF2F2F2F),
                width: 1,
              ),
              columnWidths: const {
                0: FixedColumnWidth(140),
                1: FixedColumnWidth(100),
                2: FixedColumnWidth(100),
                3: FixedColumnWidth(130),
                4: FixedColumnWidth(130),
                5: FixedColumnWidth(130),
              },
              children: [
                // Header row
                TableRow(
                  decoration: const BoxDecoration(
                    color: Color(0xFF2F2F2F),
                  ),
                  children: [
                    _buildTableCell('Component', isHeader: true),
                    _buildTableCell('Rate', isHeader: true),
                    _buildTableCell('Weight', isHeader: true),
                    _buildTableCell('Value', isHeader: true),
                    _buildTableCell('Discount', isHeader: true),
                    _buildTableCell('Final Value', isHeader: true),
                  ],
                ),
                // Gold row
                TableRow(
                  children: [
                    _buildTableCell('${_getPurityDisplay(purity)} ${material == 'silver' ? 'Silver' : 'Gold'}'),
                    _buildTableCell(weightValue > 0 ? '${_formatNumber(ratePerGram)}' : '-'),
                    _buildTableCell(weightValue > 0 ? '${weightValue.toStringAsFixed(3)}' : '-'),
                    _buildTableCell('₹${_formatNumber(goldValue)}'),
                    _buildTableCell(goldDiscount > 0 ? '-₹${_formatNumber(goldDiscount)}' : '-', textColor: goldDiscount > 0 ? Colors.green : null),
                    _buildTableCell('₹${_formatNumber(goldFinal)}'),
                  ],
                ),
                // Stone row(s)
                if (stoneValue > 0 || stoneDisplay.isNotEmpty)
                  TableRow(
                    children: [
                      _buildTableCell(stoneDisplay.isNotEmpty ? '$stoneDisplay $stoneCount Nos' : '$stoneCount Nos'),
                      _buildTableCell('-'),
                      _buildTableCell(stoneWeight > 0 ? '${stoneWeight.toStringAsFixed(2)}' : '-'),
                      _buildTableCell('₹${_formatNumber(stoneValue)}'),
                      _buildTableCell(stoneDiscount > 0 ? '-₹${_formatNumber(stoneDiscount)}' : '-', textColor: stoneDiscount > 0 ? Colors.green : null),
                      _buildTableCell('₹${_formatNumber(stoneFinal)}'),
                    ],
                  ),
                // Making Charges row
                TableRow(
                  children: [
                    _buildTableCell('Making Charges'),
                    _buildTableCell('-'),
                    _buildTableCell('-'),
                    _buildTableCell('₹${_formatNumber(makingChargesAmount)}'),
                    _buildTableCell(mcDiscount > 0 ? '-₹${_formatNumber(mcDiscount)}' : '-', textColor: mcDiscount > 0 ? Colors.green : null),
                    _buildTableCell('₹${_formatNumber(mcFinal)}'),
                  ],
                ),
                // Other Charges row
                if (otherCharges > 0)
                  TableRow(
                    children: [
                      _buildTableCell('Other Charges'),
                      _buildTableCell('-'),
                      _buildTableCell('-'),
                      _buildTableCell('₹${_formatNumber(otherCharges)}'),
                      _buildTableCell(otherDiscount > 0 ? '-₹${_formatNumber(otherDiscount)}' : '-', textColor: otherDiscount > 0 ? Colors.green : null),
                      _buildTableCell('₹${_formatNumber(otherFinal)}'),
                    ],
                  ),
                // Total row (before GST)
                TableRow(
                  children: [
                    _buildTableCell('Total (Excl. GST)'),
                    _buildTableCell(''),
                    _buildTableCell(''),
                    _buildTableCell('₹${_formatNumber(subtotal)}'),
                    _buildTableCell(discountAmount > 0 ? '-₹${_formatNumber(discountAmount)}' : '-', textColor: discountAmount > 0 ? const Color(0xFF4CAF50) : null),
                    _buildTableCell('₹${_formatNumber(priceAfterDiscount)}'),
                  ],
                ),
                // GST row
                TableRow(
                  children: [
                    _buildTableCell('GST(3%)'),
                    _buildTableCell(''),
                    _buildTableCell(''),
                    _buildTableCell('₹${_formatNumber(gstOnOriginal)}'),
                    _buildTableCell(''),
                    _buildTableCell('₹${_formatNumber(gstAmount)}'),
                  ],
                ),
                // Grand Total row
                TableRow(
                  decoration: BoxDecoration(
                    color: const Color(0xFF2F2F2F).withOpacity(0.5),
                  ),
                  children: [
                    _buildTableCell('Grand Total', isBold: true),
                    _buildTableCell(''),
                    _buildTableCell(''),
                    _buildTableCell('₹${_formatNumber(subtotal + gstOnOriginal)}'),
                    _buildTableCell(''),
                    _buildTableCell('₹${_formatNumber(finalPrice)}', isBold: true),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTableCell(String text, {bool isHeader = false, bool isBold = false, Color? textColor}) {
    final color = textColor ?? (isHeader ? const Color(0xFFD4AF37) : const Color(0xFFFFFFFF));
    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: Text(
        text,
        style: GoogleFonts.inter(
          fontSize: isHeader ? 12 : 13,
          fontWeight: isHeader || isBold ? FontWeight.w600 : FontWeight.normal,
          color: color,
        ),
      ),
    );
  }

  String _getPurityDisplay(String purity) {
    if (purity.toLowerCase().contains('k') || purity.toLowerCase().contains('karat')) {
      return purity.toUpperCase();
    }
    // Handle numeric purity - convert percentage to karat
    final numValue = double.tryParse(purity);
    if (numValue != null) {
      // If purity is stored as percentage (e.g., 99.9, 91.6, 90.0)
      // Convert to karat format
      if (numValue >= 99.0 && numValue <= 100.0) {
        return '24K'; // 99.9% = 24K
      } else if (numValue >= 95.0 && numValue < 99.0) {
        return '23K'; // 95.8% = 23K
      } else if (numValue >= 91.0 && numValue < 95.0) {
        return '22K'; // 91.6% = 22K
      } else if (numValue >= 87.0 && numValue < 91.0) {
        return '21K'; // 87.5% = 21K
      } else if (numValue >= 83.0 && numValue < 87.0) {
        return '20K'; // 83.3% = 20K
      } else if (numValue >= 79.0 && numValue < 83.0) {
        return '19K'; // 79.1% = 19K
      } else if (numValue >= 75.0 && numValue < 79.0) {
        return '18K'; // 75.0% = 18K
      } else if (numValue >= 70.0 && numValue < 75.0) {
        return '17K'; // 70.8% = 17K
      } else if (numValue >= 66.0 && numValue < 70.0) {
        return '16K'; // 66.6% = 16K
      } else if (numValue >= 62.0 && numValue < 66.0) {
        return '15K'; // 62.5% = 15K
      } else if (numValue >= 58.0 && numValue < 62.0) {
        return '14K'; // 58.3% = 14K
      } else if (numValue >= 54.0 && numValue < 58.0) {
        return '13K'; // 54.1% = 13K
      } else if (numValue >= 50.0 && numValue < 54.0) {
        return '12K'; // 50.0% = 12K
      } else if (numValue >= 45.0 && numValue < 50.0) {
        return '11K'; // 45.8% = 11K
      } else if (numValue >= 41.0 && numValue < 45.0) {
        return '10K'; // 41.6% = 10K
      } else if (numValue >= 37.0 && numValue < 41.0) {
        return '9K'; // 37.5% = 9K
      } else if (numValue >= 33.0 && numValue < 37.0) {
        return '8K'; // 33.3% = 8K
      } else if (numValue > 10 && numValue < 33.0) {
        // If it's a large number like 900, it might be a typo or different format
        // Try dividing by 10 to get percentage
        final percentage = numValue / 10;
        if (percentage >= 90.0 && percentage <= 100.0) {
          return _getPurityDisplay(percentage.toString());
        }
        // Otherwise return as is with one decimal
        return numValue.toStringAsFixed(1);
      } else {
        // For other numeric values (like silver purity 91.6), return with one decimal
      return numValue.toStringAsFixed(1);
      }
    }
    return purity;
  }

  // Get karat rate multiplier based on karat/purity
  double _getKaratMultiplier(String purity) {
    // Karat data with purity percentages and multipliers
    final Map<String, double> karatMultipliers = {
      '24k': 1.000,
      '23k': 0.958,
      '22k': 0.916,
      '21k': 0.875,
      '20k': 0.833,
      '19k': 0.791,
      '18k': 0.750,
      '17k': 0.708,
      '16k': 0.666,
      '15k': 0.625,
      '14k': 0.583,
      '13k': 0.541,
      '12k': 0.500,
      '11k': 0.458,
      '10k': 0.416,
      '9k': 0.375,
      '8k': 0.333,
    };
    
    // Try to match karat format (e.g., "22K", "22k", "22")
    final purityLower = purity.toLowerCase().trim();
    
    // Direct match
    if (karatMultipliers.containsKey(purityLower)) {
      return karatMultipliers[purityLower]!;
    }
    
    // Try to extract karat number (e.g., "22K" -> "22k")
    final karatMatch = RegExp(r'(\d+)\s*k').firstMatch(purityLower);
    if (karatMatch != null) {
      final karatKey = '${karatMatch.group(1)}k';
      if (karatMultipliers.containsKey(karatKey)) {
        return karatMultipliers[karatKey]!;
      }
    }
    
    // Try numeric purity percentage (e.g., "91.6" for 22K)
    final numValue = double.tryParse(purity);
    if (numValue != null) {
      // Convert purity percentage to multiplier (e.g., 91.6% -> 0.916)
      if (numValue > 1 && numValue <= 100) {
        return numValue / 100;
      } else if (numValue <= 1) {
        return numValue;
      }
    }
    
    // Default to 22K (0.916) if no match
    return 0.916;
  }

  // Get rate per gram based on karat (fetching ONLY from Supabase metal_pricing table)
  double _getRatePerGram(String purity) {
    debugPrint('🔍 _getRatePerGram called with purity: "$purity"');
    
    // Metal pricing must be loaded from Supabase
    if (_metalPricing == null || _metalPricing!.isEmpty) {
      debugPrint('❌ Metal pricing not loaded from Supabase. Please ensure metal_pricing table exists and has data.');
      debugPrint('   _metalPricing is null: ${_metalPricing == null}');
      debugPrint('   _metalPricing is empty: ${_metalPricing?.isEmpty ?? true}');
      // Return 0 to indicate rate not available - this will show 0 in price calculations
      return 0.0;
    }
    
    final purityLower = purity.toLowerCase().trim();
    debugPrint('   Normalized purity: "$purityLower"');
    
    // Determine metal type (default to gold)
    final product = _product ?? widget.product;
    final material = product['material']?.toString().toLowerCase() ?? 
                     product['metal_type']?.toString().toLowerCase() ?? 
                     'gold';
    debugPrint('   Product material/metal_type: "$material"');
    
    // Match metal type - check for silver, platinum, or default to gold
    String metalType = 'gold';
    if (material.contains('silver')) {
      metalType = 'silver';
    } else if (material.contains('platinum')) {
      metalType = 'platinum';
    } else {
      metalType = 'gold';
    }
    debugPrint('   Determined metal type: "$metalType"');
    
    // Check if metal type exists in pricing data
    if (!_metalPricing!.containsKey(metalType)) {
      debugPrint('❌ Metal type "$metalType" not found in metal_pricing table');
      debugPrint('   Available metal types: ${_metalPricing!.keys.join(", ")}');
      return 0.0;
    }
    
    final availablePurities = _metalPricing![metalType]!.keys.toList();
    debugPrint('   Available purities for $metalType: ${availablePurities.join(", ")}');
    
    // Try direct match first
    if (_metalPricing![metalType]!.containsKey(purityLower)) {
      final rate = _metalPricing![metalType]![purityLower]!;
      debugPrint('✅ Using Supabase rate for $metalType $purityLower: ₹$rate/gram');
      return rate;
    }
    
    // For silver: try numeric fineness match first (925, 900, 923, etc.)
    if (metalType == 'silver') {
      // Try direct numeric match (e.g., "925", "900")
      final numericMatch = RegExp(r'^(\d+)').firstMatch(purityLower);
      if (numericMatch != null) {
        final numericKey = numericMatch.group(1)!;
        debugPrint('   Extracted numeric key for silver: "$numericKey"');
        if (_metalPricing![metalType]!.containsKey(numericKey)) {
          final rate = _metalPricing![metalType]![numericKey]!;
          debugPrint('✅ Using Supabase rate for $metalType $numericKey: ₹$rate/gram');
          return rate;
        }
      }
      
      // If product has "22K Silver" (incorrect format), try to extract numeric part
      if (purityLower.contains('k')) {
        final karatNumMatch = RegExp(r'(\d+)').firstMatch(purityLower);
        if (karatNumMatch != null) {
          final extractedNum = karatNumMatch.group(1)!;
          debugPrint('   Warning: Silver with karat format "$purityLower", trying to match fineness "$extractedNum"');
          // Try to match common silver fineness values
          // 22K gold ≈ 91.6% ≈ 916 fineness (but this is unusual for silver)
          // Most silver is 925, 900, 800, etc.
          // For now, try the extracted number
          if (_metalPricing![metalType]!.containsKey(extractedNum)) {
            final rate = _metalPricing![metalType]![extractedNum]!;
            debugPrint('✅ Using Supabase rate for $metalType $extractedNum: ₹$rate/gram');
            return rate;
          }
        }
      }
    }
    
    // For gold: try to extract karat number (e.g., "22K" -> "22k")
    if (metalType == 'gold') {
      final karatMatch = RegExp(r'(\d+)\s*k', caseSensitive: false).firstMatch(purityLower);
      if (karatMatch != null) {
        final karatKey = '${karatMatch.group(1)}k';
        debugPrint('   Extracted karat key: "$karatKey"');
        if (_metalPricing![metalType]!.containsKey(karatKey)) {
          final rate = _metalPricing![metalType]![karatKey]!;
          debugPrint('✅ Using Supabase rate for $metalType $karatKey: ₹$rate/gram');
          return rate;
        }
      }
    }
    
    // Try matching with original purity format (e.g., "14k (58.5%)", "925 (Sterling)")
    for (var key in availablePurities) {
      if (key.contains(purityLower) || purityLower.contains(key)) {
        final rate = _metalPricing![metalType]![key]!;
        debugPrint('✅ Using Supabase rate for $metalType (matched "$key"): ₹$rate/gram');
        return rate;
      }
    }
    
    // Rate not found in Supabase - log warning and return 0
    debugPrint('❌ Rate not found in Supabase metal_pricing table for $metalType $purity');
    debugPrint('   Searched for: "$purityLower"');
    debugPrint('   Available purities for $metalType: ${availablePurities.join(", ")}');
    debugPrint('   Please add this purity to the metal_pricing table in Supabase');
    return 0.0;
  }

  Widget _buildRelatedProducts() {
    if (_isLoadingRelated) {
      return Container(
        margin: const EdgeInsets.only(top: 4),
        padding: const EdgeInsets.all(16),
        color: const Color(0xFF1F1F1F), // Card background - dark theme
        child: const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (_relatedProducts.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(vertical: 16),
      color: const Color(0xFF1F1F1F), // Card background - dark theme
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Related Products',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: const Color(0xFFFFFFFF), // White text
              ),
            ),
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.65,
            ),
            itemCount: _relatedProducts.length,
            itemBuilder: (context, index) {
              final product = _relatedProducts[index];
              return _buildRelatedProductCard(product);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildRelatedProductCard(Map<String, dynamic> product) {
    final price = product['price'] ?? 0;
    final priceValue = (price is num) ? price.toDouble() : (double.tryParse(price.toString()) ?? 0.0);
    final formattedPrice = '₹${_formatNumber(priceValue)}';
    final imageUrl = product['image_url'] ?? product['image'];
    final productName = product['name'] ?? 'Product';
    final category = product['category'] ?? product['metal_type'] ?? '';
    
    // Get discount information
    final discountPerc = product['discount_perc'] ?? product['discount_percentage'] ?? product['discount_percent'] ?? 0.0;
    final discountPercValue = (discountPerc is num) ? discountPerc.toDouble() : (double.tryParse(discountPerc.toString()) ?? 0.0);
    
    // Calculate original price and savings
    final originalPrice = discountPercValue > 0 
        ? priceValue / (1 - (discountPercValue / 100))
        : priceValue;
    final savings = discountPercValue > 0 && originalPrice > priceValue 
        ? (originalPrice - priceValue)
        : 0.0;
    
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1F1F1F), // Card background - dark theme
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: InkWell(
        onTap: () {
          Navigator.pushNamed(
            context,
            Routes.productDetail,
            arguments: {
              'product': product,
              'onAddToCart': _onAddToCart,
              'onToggleWishlist': _onToggleWishlist,
              'isInWishlist': _isInWishlist,
            },
          );
        },
        borderRadius: BorderRadius.circular(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Product Image
            Expanded(
              flex: 2,
              child: Stack(
                children: [
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                      image: imageUrl != null && imageUrl.toString().isNotEmpty
                          ? DecorationImage(
                              image: NetworkImage(imageUrl.toString()),
                              fit: BoxFit.cover,
                            )
                          : null,
                      gradient: imageUrl == null || imageUrl.toString().isEmpty
                          ? LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                const Color(0xFFE5C158),
                                const Color(0xFFD4AF37),
                              ],
                            )
                          : null,
                    ),
                    child: imageUrl == null || imageUrl.toString().isEmpty
                        ? const Center(
                            child: Icon(
                              Icons.inventory_2,
                              size: 30,
                              color: const Color(0xFFFFFFFF),
                            ),
                          )
                        : null,
                  ),
                  // Stock indicator (only show if out of stock)
                  Positioned(
                    top: 8,
                    left: 8,
                    child: _buildStockBadgeForProduct(product),
                  ),
                  // Discount badge overlay (top right)
                  if (discountPercValue > 0 && originalPrice > priceValue)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${discountPercValue.toStringAsFixed(0)}% OFF',
                          style: GoogleFonts.inter(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ),
                ],
              ),
            ),
            // Product Info
            Expanded(
              flex: 1,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            productName,
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFFFFFFFF),
                              height: 1.15,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (category.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 0.5),
                              child: Text(
                                category.toString(),
                                style: GoogleFonts.inter(
                                  fontSize: 9,
                                  color: const Color(0xFFBDBDBD),
                                  height: 1.0,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                      ),
                    ),
                    // Price with discount display (compact with visible discount badge)
                    Flexible(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // All price info in a single row
                          if (discountPercValue > 0 && originalPrice > priceValue) ...[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '₹${_formatNumber(originalPrice)}',
                                  style: GoogleFonts.inter(
                                    fontSize: 7,
                                    fontWeight: FontWeight.normal,
                                    color: const Color(0xFFBDBDBD),
                                    decoration: TextDecoration.lineThrough,
                                  ),
                                ),
                                const SizedBox(width: 3),
                    Text(
                      formattedPrice,
                      style: GoogleFonts.inter(
                                    fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFFD4AF37),
                      ),
                    ),
                  ],
                ),
                          ] else ...[
                            // No discount - just show price
                            Text(
                              formattedPrice,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFFD4AF37),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSpecRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: const Color(0xFFBDBDBD), // Light grey text
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.inter(
                fontSize: 14,
                color: const Color(0xFFFFFFFF), // White text
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar(String formattedPrice) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1F1F1F), // Card background - dark theme
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total: $formattedPrice',
                  style: GoogleFonts.inter(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFFFFFFF), // White text
                  ),
                ),
                Text(
                  'Including all taxes',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: const Color(0xFFBDBDBD), // Light grey text
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          SizedBox(
            width: 120,
            height: 50,
            child: ElevatedButton(
              onPressed: () {
                _showPaymentOptions();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD4AF37), // Gold accent
                foregroundColor: const Color(0xFFFFFFFF),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                'Buy Now',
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

  void _showPaymentOptions() {
    // Check merchant subscription for EMI eligibility
    final isEmiEnabled = _merchantPlan == 'growth_60' || _merchantPlan == 'growth_90';
    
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
                'How would you like to pay for this item?',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: const Color(0xFFBDBDBD),
                ),
              ),
              const SizedBox(height: 20),
              
              // Buy / Direct Payment Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                  Navigator.pop(context); // Close dialog
                  
                  // Step 1: Check for existing addresses
                  try {
                    final locationService = LocationService();
                    final addresses = await locationService.getUserAddresses();
                    
                    Map<String, dynamic>? selectedAddress;
                    
                    if (addresses.isNotEmpty) {
                      // Scenario A: Auto-select default or first address
                      selectedAddress = addresses.firstWhere(
                        (addr) => addr['is_default'] == true,
                        orElse: () => addresses.first,
                      );
                    } else {
                      // Scenario B: No address, go to selection screen
                      if (context.mounted) {
                        final result = await Navigator.pushNamed(
                          context, 
                          Routes.savedAddresses,
                          arguments: {'isSelectionMode': true},
                        );
                        if (result != null && result is Map<String, dynamic>) {
                          selectedAddress = result;
                        }
                      }
                    }
                    
                    if (selectedAddress != null && context.mounted) {
                      // Normalize address data for PaymentGatewayScreen
                      final formattedAddress = {
                        'id': selectedAddress['id'],
                        'type': selectedAddress['address_type'] ?? selectedAddress['type'] ?? 'Home',
                        'address': selectedAddress['line1'] ?? selectedAddress['address'] ?? '',
                        'city': selectedAddress['city'] ?? '',
                        'state': selectedAddress['state'] ?? '',
                        'pincode': selectedAddress['pin_code'] ?? selectedAddress['pincode'] ?? '',
                        'country': selectedAddress['country'] ?? 'India',
                      };

                      // Step 2: Proceed to Order Summary & Payment
                      // Calculate total amount
                      final product = _product ?? widget.product;
                      final price = (product['price'] is int) 
                          ? (product['price'] as int).toDouble() 
                          : (product['price'] as double? ?? 0.0);
                      
                      Navigator.pushNamed(
                        context, 
                        Routes.paymentGateway,
                        arguments: {
                          'isCartCheckout': false,
                          'product': product,
                          'quantity': 1,
                          'totalAmount': price, // Pass explicit total
                          'shippingAddress': formattedAddress,
                        },
                      );
                    }
                  } catch (e) {
                    debugPrint('Error fetching addresses: $e');
                    // Fallback to manual selection if error
                    if (context.mounted) {
                      final result = await Navigator.pushNamed(
                        context, 
                        Routes.savedAddresses,
                        arguments: {'isSelectionMode': true},
                      );
                      
                      if (result != null && result is Map<String, dynamic> && context.mounted) {
                         final product = _product ?? widget.product;
                         final price = (product['price'] is int) 
                            ? (product['price'] as int).toDouble() 
                            : (product['price'] as double? ?? 0.0);
                            
                         Navigator.pushNamed(
                          context, 
                          Routes.paymentGateway,
                          arguments: {
                            'isCartCheckout': false,
                            'product': product,
                            'quantity': 1,
                            'totalAmount': price,
                            'shippingAddress': result,
                          },
                        );
                      }
                    }
                  }
                },
                icon: const Icon(Icons.shopping_bag, color: const Color(0xFFFFFFFF)),
                label: const Text('Buy'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade700,
                  foregroundColor: const Color(0xFFFFFFFF),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
            
            const SizedBox(height: 12),
            
            // Finance / EMI Button (Conditional)
            if (isEmiEnabled)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    _showTenureOptions();
                  },
                  icon: const Icon(Icons.account_balance, color: const Color(0xFFFFFFFF)),
                  label: const Text('Finance / EMI'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD4AF37),
                    foregroundColor: const Color(0xFFFFFFFF),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              )
            else
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.lock_outline, color: Colors.grey.shade500, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'EMI options not available for this merchant (Standard Plan)',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: Colors.grey.shade500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
    },
  );
}

  void _showTenureOptions() {
    final tenures = [6, 12, 18, 24, 30, 36];
    final product = _product ?? widget.product;
    final basePrice = product['price'] ?? 0;
    final priceValue = (basePrice is num) ? basePrice.toDouble() : (double.tryParse(basePrice.toString()) ?? 0.0);
    final price = priceValue * _selectedQuantity; // Total price including quantity
    // Fetch interest rate from product table, default to 12.0% if not available
    final interestRate = (product['interest_rate'] != null)
        ? double.tryParse(product['interest_rate'].toString()) ?? 12.0
        : 12.0;
    
    // Debug logging to verify interest rate is fetched correctly
    debugPrint('💰 EMI Plan - Product: ${product['name'] ?? 'Unknown'}');
    debugPrint('   Product ID: ${product['id']}');
    debugPrint('   Merchant ID: ${product['merchant_id']}');
    debugPrint('   Base Price: ₹$priceValue');
    debugPrint('   Quantity: $_selectedQuantity');
    debugPrint('   Total Price: ₹$price');
    debugPrint('   Interest Rate from DB: ${product['interest_rate']}');
    debugPrint('   Interest Rate Used: $interestRate%');
    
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
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1F1F1F),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: const Color(0xFF2F2F2F),
                                  width: 1,
                                ),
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
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFFFFFFFF),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Product Price:',
                                        style: GoogleFonts.inter(
                                          color: const Color(0xFFBDBDBD),
                                        ),
                                      ),
                                      Text(
                                        '₹${_formatNumber(price)}',
                                        style: GoogleFonts.inter(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          color: const Color(0xFFD4AF37),
                                        ).copyWith(
                                          fontFamilyFallback: const ['Noto Sans', 'Roboto', 'Arial'],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Interest rate:',
                                        style: GoogleFonts.inter(
                                          fontSize: 13,
                                          color: const Color(0xFFBDBDBD),
                                        ),
                                      ),
                                      Text(
                                        '${interestRate}% p.a.',
                                        style: GoogleFonts.inter(
                                          fontSize: 13,
                                          color: const Color(0xFFBDBDBD),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            // Downpayment Selection
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1F1F1F),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: const Color(0xFF2F2F2F),
                                  width: 1,
                                ),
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
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFFFFFFFF),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  DropdownButtonFormField<int>(
                                    value: selectedDownpayment,
                                    decoration: InputDecoration(
                                      labelText: 'Select Downpayment Percentage',
                                      labelStyle: const TextStyle(color: Color(0xFFBDBDBD)),
                                      fillColor: const Color(0xFF2F2F2F),
                                      filled: true,
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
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
                                        final downpaymentAmount = (price.toDouble() * percentage / 100);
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
                              final downpaymentAmount = (price.toDouble() * percentage / 100);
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
                              // Debug: Print calculation values
                              final dpAmount = (price.toDouble() * value! / 100);
                              final remAmount = price.toDouble() - dpAmount;
                              debugPrint('🔄 Downpayment changed to $value%');
                              debugPrint('   Downpayment Amount: ₹$dpAmount');
                              debugPrint('   Remaining Amount: ₹$remAmount');
                            },
                          ),
                                  if (selectedDownpayment != null) ...[
                                    const SizedBox(height: 8),
                                    Builder(
                                      builder: (context) {
                                        // Calculate downpayment and remaining amount consistently
                                        final downpaymentAmount = selectedDownpayment != null 
                                            ? (price.toDouble() * selectedDownpayment! / 100)
                                            : 0.0;
                                        final remainingAmount = price.toDouble() - downpaymentAmount;
                                        
                                        return Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: Colors.green.withOpacity(0.2),
                                            borderRadius: BorderRadius.circular(12),
                                            border: Border.all(color: Colors.green.withOpacity(0.5)),
                                          ),
                                          child: Column(
                                            children: [
                                              // Downpayment row
                                              Row(
                                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      'Downpayment:',
                                                      style: GoogleFonts.inter(
                                                        fontSize: 13,
                                                        color: Colors.green.shade300,
                                                      ),
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                  Text(
                                                    '₹${NumberFormat('#,##,###').format(downpaymentAmount.round())}',
                                                    style: GoogleFonts.inter(
                                                      fontSize: 14,
                                                      fontWeight: FontWeight.w600,
                                                      color: Colors.green.shade300,
                                                    ).copyWith(
                                                      fontFamilyFallback: const ['Noto Sans', 'Roboto', 'Arial'],
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 8),
                                              // Remaining Amount row
                                              Row(
                                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      'EMI Amount:',
                                                      style: GoogleFonts.inter(
                                                        fontSize: 13,
                                                        color: Colors.green.shade300,
                                                      ),
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                  Text(
                                                    '₹${NumberFormat('#,##,###').format(remainingAmount.round())}',
                                                    style: GoogleFonts.inter(
                                                      fontSize: 14,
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
                            const SizedBox(height: 8),
                            // Tenure Selection Section
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1F1F1F),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: const Color(0xFF2F2F2F),
                                  width: 1,
                                ),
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
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFFFFFFFF),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  DropdownButtonFormField<int>(
                                    value: selectedTenure,
                                    decoration: InputDecoration(
                                      labelText: 'Tenure (Months)',
                                      labelStyle: const TextStyle(color: Color(0xFFBDBDBD)),
                                      prefixIcon: const Icon(Icons.calendar_today, color: Color(0xFFBDBDBD)),
                                      fillColor: const Color(0xFF2F2F2F),
                                      filled: true,
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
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
                                    icon: const Icon(
                                      Icons.arrow_drop_down,
                                      color: Color(0xFFBDBDBD),
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    elevation: 8,
                                    menuMaxHeight: 300,
                                    items: tenures.map((int tenure) {
                                      // Calculate EMI on remaining amount after downpayment
                                      final downpaymentAmount = selectedDownpayment != null 
                                          ? (price.toDouble() * selectedDownpayment! / 100)
                                          : 0.0;
                                      final remainingAmount = price.toDouble() - downpaymentAmount;
                                      final emi = _calculateEMI(remainingAmount, tenure, interestRate);
                                      
                                      // Debug: Print EMI calculation details (only for first tenure to avoid spam)
                                      if (tenure == tenures.first) {
                                        debugPrint('📊 EMI Calculation for ${tenure} months:');
                                        debugPrint('   Product Price: ₹$price');
                                        debugPrint('   Downpayment: ${selectedDownpayment ?? 0}% = ₹$downpaymentAmount');
                                        debugPrint('   Remaining Amount: ₹$remainingAmount');
                                        debugPrint('   Interest Rate: $interestRate% p.a.');
                                        debugPrint('   Monthly EMI: ₹$emi');
                                      }
                                      
                                      return DropdownMenuItem<int>(
                                        value: tenure,
                                        child: Text(
                                          '$tenure months',
                                          style: GoogleFonts.inter(
                                            fontSize: 16,
                                            color: const Color(0xFFFFFFFF),
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                    onChanged: (int? newValue) {
                                      if (newValue != null) {
                                        setState(() {
                                          selectedTenure = newValue;
                                        });
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                            if (selectedTenure != null) ...[
                              const SizedBox(height: 8),
                              Builder(
                                builder: (context) {
                                  // Calculate downpayment and principal amount
                                  // Principal (P) = Product Price - Downpayment
                                  final downpaymentAmount = selectedDownpayment != null 
                                      ? (price.toDouble() * selectedDownpayment! / 100)
                                      : 0.0;
                                  final principalAmount = price.toDouble() - downpaymentAmount;
                                  
                                  // Calculate Monthly EMI using the formula: E = P ⋅ r ⋅ ( (1 + r)^n / ((1 + r)^n - 1) )
                                  // Where P = Principal (Product Price - Downpayment)
                                  final selectedEMI = _calculateEMI(principalAmount, selectedTenure!, interestRate, isFinalCalculation: true);
                                  
                                  // Calculate Total EMI Amount = EMI × Tenure
                                  final totalEMIAmount = selectedEMI * selectedTenure!;
                                  
                                  // Calculate Interest Amount = Total EMI Amount - Principal
                                  final interestAmount = totalEMIAmount - principalAmount;
                                  
                                  // Total Amount = Principal + Interest
                                  final totalAmount = principalAmount + interestAmount;
                                  
                                  // Debug: Print calculation details
                                  debugPrint('🔍 EMI Calculation (Using Correct Formula):');
                                  debugPrint('   Product Price: ₹${price.toStringAsFixed(2)}');
                                  debugPrint('   Downpayment: ${selectedDownpayment}% = ₹${downpaymentAmount.toStringAsFixed(2)}');
                                  debugPrint('   Principal (P) = Product Price - Downpayment: ₹${principalAmount.toStringAsFixed(2)}');
                                  debugPrint('   Interest Rate: $interestRate% p.a.');
                                  debugPrint('   Tenure: ${selectedTenure} months');
                                  debugPrint('   Monthly EMI (E): ₹${selectedEMI.toStringAsFixed(2)}');
                                  debugPrint('   Total EMI Amount (EMI × Tenure): ₹${totalEMIAmount.toStringAsFixed(2)}');
                                  debugPrint('   Interest Amount = Total EMI Amount - Principal: ₹${interestAmount.toStringAsFixed(2)}');
                                  debugPrint('   Total Amount = Principal + Interest: ₹${totalAmount.toStringAsFixed(2)}');
                                  
                                  return Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Colors.green.withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: Colors.green.withOpacity(0.5)),
                                    ),
                                    child: Column(
                                      children: [
                                        // Monthly EMI
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              'Monthly EMI',
                                              style: GoogleFonts.inter(
                                                fontSize: 13,
                                                color: Colors.green.shade300,
                                              ),
                                            ),
                                            Text(
                                              '₹${NumberFormat('#,##,###').format(selectedEMI.round())}',
                                              style: GoogleFonts.inter(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.green.shade300,
                                              ).copyWith(
                                                fontFamilyFallback: const ['Noto Sans', 'Roboto', 'Arial'],
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        // Total Interest
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              'Total Interest',
                                              style: GoogleFonts.inter(
                                                fontSize: 13,
                                                color: Colors.green.shade300,
                                              ),
                                            ),
                                            Text(
                                              '₹${NumberFormat('#,##,###').format(interestAmount.round())}',
                                              style: GoogleFonts.inter(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.green.shade300,
                                              ).copyWith(
                                                fontFamilyFallback: const ['Noto Sans', 'Roboto', 'Arial'],
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Divider(color: Colors.green.shade300),
                                        const SizedBox(height: 6),
                                        // Total Amount
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              'Total Amount',
                                              style: GoogleFonts.inter(
                                                fontSize: 14,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.green.shade300,
                                              ),
                                            ),
                                            Text(
                                              '₹${NumberFormat('#,##,###').format(totalAmount.round())}',
                                              style: GoogleFonts.inter(
                                                fontSize: 16,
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
                                // Calculate using correct EMI formula
                                // Principal (P) = Product Price - Downpayment
                                final downpaymentAmount = selectedDownpayment != null 
                                    ? (price.toDouble() * selectedDownpayment! / 100)
                                    : 0.0;
                                final principalAmount = price.toDouble() - downpaymentAmount;
                                
                                // Calculate Monthly EMI using formula: E = P ⋅ r ⋅ ( (1 + r)^n / ((1 + r)^n - 1) )
                                final selectedEMI = _calculateEMI(principalAmount, selectedTenure!, interestRate, isFinalCalculation: true);
                                
                                // Calculate Total EMI Amount = EMI × Tenure
                                final totalEMIAmount = selectedEMI * selectedTenure!;
                                
                                // Calculate Interest Amount = Total EMI Amount - Principal
                                final interestAmount = totalEMIAmount - principalAmount;
                                
                                // Total Amount = Principal + Interest
                                final totalAmount = principalAmount + interestAmount;
                                
                                Navigator.pop(context);
                                // Pass principal amount, total amount, calculated EMI, and interest rate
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

  IconData _getTenureIcon(int tenure) {
    switch (tenure) {
      case 6:
        return Icons.schedule;
      case 12:
        return Icons.account_balance;
      case 18:
        return Icons.calendar_today;
      case 24:
        return Icons.description;
      case 30:
        return Icons.inventory;
      case 36:
        return Icons.timeline;
      default:
        return Icons.schedule;
    }
  }

  void _redirectToPaymentGateway({String? initialMethod}) {
    final product = _product ?? widget.product;
    final stockQty = _getStockQuantity(product);
    
    // Check stock availability
    if (stockQty <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Product is out of stock'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    
    // Check if selected quantity exceeds available stock
    if (_selectedQuantity > stockQty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Only $stockQty items available in stock'),
          backgroundColor: Colors.orange,
        ),
      );
      setState(() {
        _selectedQuantity = stockQty;
      });
      return;
    }
    
    // Navigate to payment gateway screen
    Navigator.pushNamed(
      context,
      Routes.paymentGateway,
      arguments: {
        'product': product,
        'totalAmount': _getTotalPrice(product),
        'productName': product['name'] ?? 'Product',
        'quantity': _selectedQuantity,
        'merchantPlan': _merchantPlan, // Pass the fetched plan
        'initialMethod': initialMethod, // Pass initial method if any
      },
    ).then((_) {
      // Reload product data to refresh stock after purchase
      if (mounted) {
        _loadProductData();
      }
    });
  }
  
  /// Reload product data to refresh stock
  Future<void> _loadProductData() async {
    final product = _product ?? widget.product;
    final productId = product['id']?.toString();
    
    if (productId == null || productId.isEmpty) return;
    
    try {
      // Use SupabaseService to fetch updated product
      final updatedProduct = await _supabaseService.fetchMerchantProducts(product['merchant_id']?.toString() ?? '')
          .then((products) => products.firstWhere(
                (p) => p['id']?.toString() == productId,
                orElse: () => product,
              ));
      
      if (mounted && updatedProduct != null) {
        setState(() {
          _product = updatedProduct;
        });
      }
    } catch (e) {
      debugPrint('Error reloading product data: $e');
    }
  }

  void _redirectToLoanApplication(int tenure, int? downpaymentPercentage, double downpaymentAmount, double principalAmount, double totalAmount, double interestRate, double calculatedEMI) {
    final product = _product ?? widget.product;
    
    // Navigate to loan application with pre-filled tenure, downpayment, principal amount, total amount, and interest rate
    Navigator.pushNamed(
      context,
      '/loan/application',
      arguments: {
        'loanType': product['category'] ?? 'General',
        'applicationType': 'user_application',
        'productId': product['id'],
        'productName': product['name'],
        'productPrice': product['price'],
        'productImageUrl': product['image_url'] ?? product['image'] ?? '',
        'productCategory': product['category'],
        'merchantId': product['merchant_id'],
        'quantity': _selectedQuantity, // Pass quantity for stock decrease
        'isProductPurchase': true, // Mark as product purchase
        'tenure': tenure,
        'downpaymentPercentage': downpaymentPercentage ?? 10, // Pass downpayment percentage
        'downpaymentAmount': downpaymentAmount, // Pass actual downpayment amount from EMI plan
        'principalAmount': principalAmount, // Pass principal amount (Product Price - Downpayment)
        'totalAmount': totalAmount, // Pass total amount (Principal + Interest) from EMI details
        'interestRate': interestRate, // Pass interest rate from product/EMI plan
        'calculatedEMI': calculatedEMI, // Pass the calculated EMI from EMI plan (using total amount as principal)
        'preFilled': true,
      },
    ).then((result) {
      // If user clicked back from loan application, show EMI plan modal again immediately
      if (result != null && result is Map && result['showEMIPlan'] == true) {
        // Show the EMI plan selection modal immediately after navigation completes
        // Use microtask to ensure it runs in the next event loop cycle, avoiding any flash
        Future.microtask(() {
          if (mounted) {
            _showTenureOptions();
          }
        });
      }
    });
  }

  String _getDeliveryDate(int daysFromNow) {
    final now = DateTime.now();
    final deliveryDate = now.add(Duration(days: daysFromNow));
    
    // Format the date as "Wednesday, 22 October" or "Tuesday, 21 October"
    final dayName = DateFormat('EEEE').format(deliveryDate);
    final dayNumber = deliveryDate.day;
    final monthName = DateFormat('MMMM').format(deliveryDate);
    
    return '$dayName, $dayNumber $monthName';
  }

  String _getOfferEndDate() {
    final now = DateTime.now();
    // Set offer to expire 30 days from now
    final endDate = now.add(Duration(days: 30));
    
    // Format as "23rd Oct, 2025" or similar
    final day = endDate.day;
    final month = DateFormat('MMM').format(endDate);
    final year = endDate.year;
    
    // Add ordinal suffix (st, nd, rd, th)
    String daySuffix;
    if (day >= 11 && day <= 13) {
      daySuffix = 'th';
    } else {
      switch (day % 10) {
        case 1: daySuffix = 'st'; break;
        case 2: daySuffix = 'nd'; break;
        case 3: daySuffix = 'rd'; break;
        default: daySuffix = 'th'; break;
      }
    }
    
    return '$day$daySuffix $month, $year';
  }

  /// Calculate EMI using the standard formula:
  /// E = P ⋅ r ⋅ ( (1 + r)^n / ( (1 + r)^n - 1 ) )
  /// 
  /// Where:
  /// - E = EMI (Equated Monthly Installment)
  /// - P = Principal Loan Amount (Product Price - Downpayment)
  /// - r = Monthly interest rate (Annual Rate / 12 / 100)
  /// - n = Loan tenure in months
  /// 
  /// [principal] - Principal loan amount (Product Price - Downpayment Amount)
  /// [tenureMonths] - Loan tenure in number of months
  /// [annualRate] - Annual interest rate as a percentage (e.g., 10.5 for 10.5%)
  /// Returns the calculated EMI amount
  double _calculateEMI(double principal, int tenureMonths, double annualRate, {bool isFinalCalculation = false}) {
    if (principal <= 0 || tenureMonths <= 0 || annualRate <= 0) return 0;
    
    // Calculate monthly interest rate: r = Annual Rate / 12 / 100
    // Example: If annual rate is 10.5%, then r = 10.5 / 12 / 100 = 0.00875
    final r = annualRate / 12 / 100;
    
    // Calculate (1 + r)^n
    final onePlusRToN = pow(1 + r, tenureMonths);
    
    // Apply the formula: E = P ⋅ r ⋅ ( (1 + r)^n / ( (1 + r)^n - 1 ) )
    final emi = principal * r * (onePlusRToN / (onePlusRToN - 1));
    
    // Debug: Print detailed calculation steps only for final calculation
    if (isFinalCalculation) {
      debugPrint('📐 EMI Formula Calculation (Using Total Amount as Principal):');
      debugPrint('   P (Principal): ₹${principal.toStringAsFixed(2)}');
      debugPrint('   r (Monthly Rate): $annualRate% / 12 / 100 = ${r.toStringAsFixed(6)}');
      debugPrint('   n (Tenure): $tenureMonths months');
      debugPrint('   (1 + r)^n: ${onePlusRToN.toStringAsFixed(6)}');
      debugPrint('   (1 + r)^n - 1: ${(onePlusRToN - 1).toStringAsFixed(6)}');
      debugPrint('   (1 + r)^n / ((1 + r)^n - 1): ${(onePlusRToN / (onePlusRToN - 1)).toStringAsFixed(6)}');
      debugPrint('   E = P × r × ((1 + r)^n / ((1 + r)^n - 1))');
      debugPrint('   E = ₹${principal.toStringAsFixed(2)} × ${r.toStringAsFixed(6)} × ${(onePlusRToN / (onePlusRToN - 1)).toStringAsFixed(6)}');
      debugPrint('   E = ₹${emi.toStringAsFixed(2)}');
    }
    
    return emi;
  }

  /// Calculate total price based on product price and selected quantity
  double _getTotalPrice(Map<String, dynamic> product) {
    final price = product['price'] ?? 0;
    final priceValue = (price is num) ? price.toDouble() : (double.tryParse(price.toString()) ?? 0.0);
    return priceValue * _selectedQuantity;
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

  /// Get stock quantity from product
  int _getStockQuantity(Map<String, dynamic> product) {
    // Try multiple field names for stock
    final stockQty = product['stock_qty'] ?? 
                     product['stock_quantity'] ?? 
                     product['stock'] ?? 
                     0;
    if (stockQty is int) return stockQty;
    if (stockQty is num) return stockQty.toInt();
    return int.tryParse(stockQty.toString()) ?? 0;
  }

  /// Build stock badge for product image (shows In Stock or Out of Stock)
  Widget _buildStockBadgeForProduct(Map<String, dynamic> product) {
    final stockQty = _getStockQuantity(product);
    final isOutOfStock = stockQty <= 0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: isOutOfStock ? Colors.red : Colors.green,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        isOutOfStock ? 'Out of Stock' : 'In Stock',
        style: GoogleFonts.inter(
          fontSize: 8,
          fontWeight: FontWeight.bold,
          color: const Color(0xFFFFFFFF),
        ),
      ),
    );
  }

  /// Build stock badge for main product image
  Widget _buildStockBadge() {
    final product = _product ?? widget.product;
    return _buildStockBadgeForProduct(product);
  }

  /// Build stock status widget with quantity
  Widget _buildStockStatus() {
    final product = _product ?? widget.product;
    final stockQty = _getStockQuantity(product);
    final isOutOfStock = stockQty <= 0;

    if (isOutOfStock) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.cancel,
                size: 16,
                color: Colors.red,
              ),
              const SizedBox(width: 4),
              Text(
                'Out of stock',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.red,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: () => _showNotifyMeDialog(product),
            icon: const Icon(Icons.notifications_outlined, size: 18),
            label: const Text('Notify Me'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFD4AF37),
              foregroundColor: const Color(0xFFFFFFFF),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      );
    }

    return Row(
      children: [
        Icon(
          Icons.check_circle,
          size: 16,
          color: Colors.green,
        ),
        const SizedBox(width: 4),
        Text(
          'In stock',
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Colors.green,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '($stockQty available)',
          style: GoogleFonts.inter(
            fontSize: 13,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }

  /// Show notify me dialog
  Future<void> _showNotifyMeDialog(Map<String, dynamic> product) async {
    final productName = product['name'] ?? 'Product';
    final productId = product['id']?.toString() ?? '';

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Notify Me',
          style: GoogleFonts.inter(fontWeight: FontWeight.bold),
        ),
        content: Text(
          'We\'ll notify you when "$productName" is back in stock.',
          style: GoogleFonts.inter(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: GoogleFonts.inter()),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await _saveOutOfStockNotification(productId, productName);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFD4AF37),
              foregroundColor: const Color(0xFFFFFFFF),
            ),
            child: Text('Notify Me', style: GoogleFonts.inter()),
          ),
        ],
      ),
    );
  }

  /// Save out of stock notification request
  Future<void> _saveOutOfStockNotification(String productId, String productName) async {
    try {
      final appState = Provider.of<AppState>(context, listen: false);
      final userId = appState.currentUser?.id;
      
      if (userId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please sign in to get notifications'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      final sb = SupabaseService();
      // Save notification preference
      await sb.createNotification({
        'user_id': userId,
        'title': 'Out of Stock Alert',
        'message': 'You will be notified when "$productName" is back in stock.',
        'type': 'info',
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('You\'ll be notified when "$productName" is back in stock!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error saving notification preference: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to set notification: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _addToCart() async {
    final product = _product ?? widget.product;
    
    try {
      // Add to cart using CartProvider
      final productToAdd = {
        ...product,
        'quantity': _selectedQuantity,
      };
      
      await context.read<CartProvider>().addToCart(productToAdd);
      
      // Call the callback to update home screen state
      _onAddToCart?.call(productToAdd);
      
      // Show added to cart modal with related products
      _showAddedToCartModal(productToAdd);
    } catch (e) {
      debugPrint('Error adding to cart: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to add to cart: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showAddedToCartModal(Map<String, dynamic> addedProduct) {
    // Get related products - prioritize same category, then any other products
    final currentCategory = addedProduct['category'] ?? addedProduct['metal_type'];
    List<Map<String, dynamic>> relatedProducts = [];
    
    // First, try to get products from the same category
    if (currentCategory != null && _relatedProducts.isNotEmpty) {
      relatedProducts = _relatedProducts
          .where((p) => 
              p['id'] != addedProduct['id'] && 
              (p['category'] == currentCategory || p['metal_type'] == currentCategory))
          .take(2)
          .toList();
    }
    
    // If not enough, get any related products
    if (relatedProducts.length < 2) {
      final additional = _relatedProducts
          .where((p) => 
              p['id'] != addedProduct['id'] && 
              !relatedProducts.any((rp) => rp['id'] == p['id']))
          .take(2 - relatedProducts.length)
          .toList();
      relatedProducts.addAll(additional);
    }
    
    // Shuffle to show variety
    relatedProducts.shuffle();
    relatedProducts = relatedProducts.take(2).toList();

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        backgroundColor: Colors.transparent,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 500),
          decoration: BoxDecoration(
            color: const Color(0xFF1F1F1F), // Card background - dark theme
            borderRadius: BorderRadius.circular(16),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Close button at top right
                Align(
                  alignment: Alignment.topRight,
                  child: IconButton(
                    icon: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2F2F2F), // Darker background
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.close,
                        color: const Color(0xFFFFFFFF),
                        size: 16,
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                
                // Added to Cart Confirmation
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      // Product Image
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: const Color(0xFF2F2F2F), // Darker background
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: (addedProduct['image_url'] != null || addedProduct['image'] != null)
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.network(
                                  addedProduct['image_url'] ?? addedProduct['image'],
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Icon(Icons.image, color: const Color(0xFFBDBDBD));
                                  },
                                ),
                              )
                            : Icon(Icons.image, color: const Color(0xFFBDBDBD)),
                      ),
                      const SizedBox(width: 12),
                      // Checkmark Icon
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: Colors.green,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check,
                          color: const Color(0xFFFFFFFF),
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Added to cart text
                      Expanded(
                        child: Text(
                          'Added to cart',
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFFFFFFF), // White text
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                
                // Pick up where you left off Section
                if (relatedProducts.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Pick up where you left off',
                        style: GoogleFonts.inter(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFFFFFFFF), // White text
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: relatedProducts.map((product) {
                        final price = product['price'] ?? 0;
                        final formattedPrice = '₹${_formatNumber(price)}';
                        final imageUrl = product['image_url'] ?? product['image'];
                        final productName = product['name'] ?? 'Product';
                        final rating = product['rating'] ?? 0.0;
                        final reviewCount = product['review_count'] ?? 0;
                        
                        return Expanded(
                          child: Container(
                            margin: const EdgeInsets.only(right: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1F1F1F), // Card background - dark theme
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFF2F2F2F)), // Dark border
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.3),
                                  blurRadius: 4,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Product Image
                                Container(
                                  height: 120,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF2F2F2F), // Darker background
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(12),
                                    ),
                                  ),
                                  child: imageUrl != null
                                      ? ClipRRect(
                                          borderRadius: const BorderRadius.vertical(
                                            top: Radius.circular(12),
                                          ),
                                          child: Image.network(
                                            imageUrl,
                                            fit: BoxFit.cover,
                                            errorBuilder: (context, error, stackTrace) {
                                              return Center(
                                                child: Icon(Icons.image, color: const Color(0xFFBDBDBD)),
                                              );
                                            },
                                          ),
                                        )
                                      : Center(
                                          child: Icon(Icons.image, color: const Color(0xFFBDBDBD)),
                                        ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // Product Name
                                      Text(
                                        productName,
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFFFFFFFF), // White text
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 4),
                                      // Rating
                                      Row(
                                        children: [
                                          Icon(Icons.star, size: 12, color: Colors.amber),
                                          const SizedBox(width: 2),
                                          Text(
                                            rating.toStringAsFixed(1),
                                            style: GoogleFonts.inter(
                                              fontSize: 11,
                                              color: const Color(0xFFFFFFFF), // White text
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            '($reviewCount)',
                                            style: GoogleFonts.inter(
                                              fontSize: 11,
                                              color: const Color(0xFFBDBDBD), // Light grey text
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      // Price
                                      Text(
                                        formattedPrice,
                                        style: GoogleFonts.inter(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          color: const Color(0xFFD4AF37), // Gold accent for price
                                        ).copyWith(
                                          fontFamilyFallback: const ['Noto Sans', 'Roboto', 'Arial'],
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      // Add to Cart Button
                                      SizedBox(
                                        width: double.infinity,
                                        child: ElevatedButton(
                                          onPressed: () async {
                                            Navigator.of(context).pop();
                                            // Add the related product to cart
                                            try {
                                              await context.read<CartProvider>().addToCart(product);
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(
                                                  content: Text('${product['name']} added to cart'),
                                                  backgroundColor: Colors.green,
                                                ),
                                              );
                                            } catch (e) {
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(
                                                  content: Text('Failed to add to cart: $e'),
                                                  backgroundColor: Colors.red,
                                                ),
                                              );
                                            }
                                          },
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: const Color(0xFFD4AF37), // Gold accent
                                            foregroundColor: const Color(0xFFFFFFFF),
                                            padding: const EdgeInsets.symmetric(vertical: 8),
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                          ),
                                          child: Text(
                                            'Add to cart',
                                            style: GoogleFonts.inter(
                                              fontSize: 11,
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
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
                
                // Bottom buttons
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1F1F1F), // Card background - dark theme
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(16),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              side: const BorderSide(color: Color(0xFF2F2F2F)), // Dark border
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: Text(
                              'Continue Shopping',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFFFFFFFF), // White text
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.of(context).pop();
                              Navigator.pushNamed(context, Routes.cart);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFD4AF37), // Gold accent
                              foregroundColor: const Color(0xFFFFFFFF),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: Text(
                              'View Cart',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                              textAlign: TextAlign.center,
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
      ),
    );
  }

  void _showShareOptions() {
    showModalBottomSheet(
      context: context,
      builder: (BuildContext context) {
        return Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Share Product',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildShareOption(
                    icon: FontAwesomeIcons.whatsapp,
                    label: 'WhatsApp',
                    color: Colors.green,
                    onTap: () => _shareToWhatsApp(),
                  ),
                  _buildShareOption(
                    icon: Icons.email,
                    label: 'Email',
                    color: Colors.blue,
                    onTap: () => _shareToEmail(),
                  ),
                  _buildShareOption(
                    icon: Icons.copy,
                    label: 'Copy Link',
                    color: Colors.grey,
                    onTap: () => _copyToClipboard(),
                  ),
                  _buildShareOption(
                    icon: Icons.more_horiz,
                    label: 'More',
                    color: Colors.orange,
                    onTap: () => _shareToMore(),
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  Widget _buildShareOption({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: () {
        Navigator.pop(context);
        onTap();
      },
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: color,
              size: 24,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // Helper method to download image and return file path
  Future<XFile?> _downloadImageForSharing(String imageUrl) async {
    try {
      debugPrint('📥 Downloading image from: $imageUrl');
      final response = await http.get(Uri.parse(imageUrl));
      debugPrint('📥 Image download response status: ${response.statusCode}');
      
      if (response.statusCode == 200) {
        final tempDir = await getTemporaryDirectory();
        final fileName = path.basename(imageUrl).split('?').first;
        // Try to get file extension from URL, default to 'jpg' if not found
        String fileExtension = 'jpg';
        if (fileName.contains('.')) {
          final ext = fileName.split('.').last.toLowerCase();
          if (['jpg', 'jpeg', 'png', 'gif', 'webp'].contains(ext)) {
            fileExtension = ext;
          }
        }
        final filePath = path.join(tempDir.path, 'product_share_${DateTime.now().millisecondsSinceEpoch}.$fileExtension');
        final file = File(filePath);
        await file.writeAsBytes(response.bodyBytes);
        
        // Verify file was created
        if (await file.exists()) {
          final fileSize = await file.length();
          debugPrint('✅ Image downloaded successfully: $filePath (${fileSize} bytes)');
          return XFile(file.path);
        } else {
          debugPrint('❌ File was not created: $filePath');
        }
      } else {
        debugPrint('❌ Failed to download image: HTTP ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('❌ Error downloading image for sharing: $e');
    }
    return null;
  }

  // Helper method to build comprehensive product details for sharing
  String _buildProductDetailsMessage() {
    final product = _product ?? widget.product;
    final productName = product['name'] ?? 'Product';
    final price = _formatNumber(product['price']);
    final description = product['description']?.toString() ?? '';
    final category = product['category']?.toString() ?? '';
    final merchantName = product['merchant_name']?.toString() ?? 'SAANVIQ';
    final rating = product['rating']?.toString() ?? '4.2';
    final stock = product['stock_quantity']?.toString() ?? product['stock']?.toString() ?? '';
    final material = product['material']?.toString() ?? '';
    final weight = product['weight']?.toString() ?? '';
    
    final buffer = StringBuffer();
    buffer.writeln('✨ $productName');
    buffer.writeln('');
    buffer.writeln('💰 Price: ₹$price');
    buffer.writeln('');
    
    if (category.isNotEmpty) {
      buffer.writeln('📦 Category: $category');
    }
    
    if (merchantName.isNotEmpty && merchantName != 'SAANVIQ') {
      buffer.writeln('🏪 Store: $merchantName');
    }
    
    if (rating.isNotEmpty) {
      buffer.writeln('⭐ Rating: $rating/5');
    }
    
    if (stock.isNotEmpty) {
      buffer.writeln('📊 Stock: $stock available');
    }
    
    if (material.isNotEmpty) {
      buffer.writeln('💎 Material: $material');
    }
    
    if (weight.isNotEmpty) {
      buffer.writeln('⚖️ Weight: $weight');
    }
    
    if (description.isNotEmpty) {
      buffer.writeln('');
      buffer.writeln('📝 Description:');
      // Limit description to first 200 characters to keep message manageable
      final shortDescription = description.length > 200 
          ? '${description.substring(0, 200)}...' 
          : description;
      buffer.writeln(shortDescription);
    }
    
    buffer.writeln('');
    buffer.writeln('🛍️ Available on SAANVIQ App');
    buffer.writeln('');
    buffer.writeln('Download the app to view more details and purchase!');
    buffer.writeln('');
    buffer.writeln('📱 Download Links:');
    buffer.writeln('');
    buffer.writeln('Android (Google Play Store):');
    buffer.writeln('https://play.google.com/store/apps/details?id=com.example.jewel_finance_app');
    buffer.writeln('');
    buffer.writeln('iOS (App Store):');
    buffer.writeln('https://apps.apple.com/app/jewel-finance/id123456789');
    buffer.writeln('');
    buffer.writeln('Or search "SAANVIQ" in your app store!');
    
    return buffer.toString();
  }

  Future<void> _shareToWhatsApp() async {
    try {
      final product = _product ?? widget.product;
      final message = _buildProductDetailsMessage();
      final imageUrl = product['image_url']?.toString() ?? product['image']?.toString();
      
      // If we have an image, use native share which will show WhatsApp in share sheet
      if (imageUrl != null && imageUrl.isNotEmpty) {
        debugPrint('📤 Sharing to WhatsApp with image...');
        final imageFile = await _downloadImageForSharing(imageUrl);
        if (imageFile != null) {
          await Share.shareXFiles([imageFile], text: message);
          debugPrint('✅ Shared to WhatsApp with image');
          return;
        } else {
          debugPrint('⚠️ Image download failed, sharing text only');
        }
      }
      
      // Fallback to URL scheme if no image or image download failed
      final encodedMessage = Uri.encodeComponent(message);
      final whatsappUrl = Uri.parse('https://wa.me/?text=$encodedMessage');
      
      if (await canLaunchUrl(whatsappUrl)) {
        await launchUrl(
          whatsappUrl,
          mode: LaunchMode.platformDefault,
        );
      } else {
        // Final fallback: native share without image
        await Share.share(message);
      }
    } catch (e) {
      debugPrint('❌ Error sharing to WhatsApp: $e');
      // Final fallback
      try {
        final product = _product ?? widget.product;
        final message = _buildProductDetailsMessage();
        final imageUrl = product['image_url']?.toString() ?? product['image']?.toString();
        if (imageUrl != null && imageUrl.isNotEmpty) {
          final imageFile = await _downloadImageForSharing(imageUrl);
          if (imageFile != null) {
            await Share.shareXFiles([imageFile], text: message);
          } else {
            await Share.share(message);
          }
        } else {
          await Share.share(message);
        }
      } catch (shareError) {
        if (mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
              content: Text('Could not open WhatsApp. Please install WhatsApp or try another option.'),
              backgroundColor: Colors.orange,
              duration: const Duration(seconds: 3),
      ),
    );
        }
      }
    }
  }

  Future<void> _shareToEmail() async {
    try {
    final product = _product ?? widget.product;
      final productName = product['name'] ?? 'Product';
      final shareText = _buildProductDetailsMessage();
      final imageUrl = product['image_url']?.toString() ?? product['image']?.toString();
      
      // If we have an image, use native share which will show email apps in share sheet
      if (imageUrl != null && imageUrl.isNotEmpty) {
        debugPrint('📤 Sharing to Email with image...');
        final imageFile = await _downloadImageForSharing(imageUrl);
        if (imageFile != null) {
          await Share.shareXFiles(
            [imageFile],
            text: shareText,
            subject: 'Amazing $productName - SAANVIQ',
          );
          debugPrint('✅ Shared to Email with image');
          return;
        } else {
          debugPrint('⚠️ Image download failed, using mailto: URL');
        }
      }
      
      // Fallback to mailto: URL if no image or image download failed
      final subject = Uri.encodeComponent('Amazing $productName - Jewel Finance');
      final body = Uri.encodeComponent(shareText);
      final emailUrl = Uri.parse('mailto:?subject=$subject&body=$body');
      
      if (await canLaunchUrl(emailUrl)) {
        await launchUrl(
          emailUrl,
          mode: LaunchMode.platformDefault,
        );
      } else {
        // Final fallback: native share without image
        await Share.share(
          shareText,
          subject: 'Amazing $productName - Jewel Finance',
        );
      }
    } catch (e) {
      debugPrint('❌ Error sharing to Email: $e');
      // Final fallback
      try {
        final product = _product ?? widget.product;
        final productName = product['name'] ?? 'Product';
        final shareText = _buildProductDetailsMessage();
        final imageUrl = product['image_url']?.toString() ?? product['image']?.toString();
        if (imageUrl != null && imageUrl.isNotEmpty) {
          final imageFile = await _downloadImageForSharing(imageUrl);
          if (imageFile != null) {
            await Share.shareXFiles(
              [imageFile],
              text: shareText,
              subject: 'Amazing $productName - SAANVIQ',
            );
          } else {
            await Share.share(
              shareText,
              subject: 'Amazing $productName - SAANVIQ',
            );
          }
        } else {
          await Share.share(
            shareText,
            subject: 'Amazing $productName - SAANVIQ',
          );
        }
      } catch (shareError) {
        if (mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
              content: Text('Could not open email app. Please install an email app or try another option.'),
              backgroundColor: Colors.orange,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }
    }
  }

  Future<void> _copyToClipboard() async {
    try {
      final shareText = _buildProductDetailsMessage();
      
      await Clipboard.setData(ClipboardData(text: shareText));
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Product details copied to clipboard!'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      debugPrint('❌ Error copying to clipboard: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to copy to clipboard: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 2),
      ),
    );
  }
    }
  }

  Future<void> _shareToMore() async {
    // Show additional share options (Instagram, Message, and native share)
    showModalBottomSheet(
      context: context,
      builder: (BuildContext context) {
        return Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'More Share Options',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildShareOption(
                    icon: Icons.photo_camera,
                    label: 'Instagram',
                    color: const Color(0xFFE4405F), // Instagram pink
                    onTap: () {
                      Navigator.pop(context);
                      _shareToInstagram();
                    },
                  ),
                  _buildShareOption(
                    icon: Icons.message,
                    label: 'Message',
                    color: Colors.blue,
                    onTap: () {
                      Navigator.pop(context);
                      _shareToMessage();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  Future<void> _shareToInstagram() async {
    try {
    final product = _product ?? widget.product;
      final productName = product['name'] ?? 'Product';
      final shareText = _buildProductDetailsMessage();
      
      // Instagram doesn't support direct text sharing via URL scheme
      // Use native share which will show Instagram in the share sheet if installed
      final imageUrl = product['image_url']?.toString() ?? product['image']?.toString();
      if (imageUrl != null && imageUrl.isNotEmpty) {
        final imageFile = await _downloadImageForSharing(imageUrl);
        if (imageFile != null) {
          await Share.shareXFiles(
            [imageFile],
            text: shareText,
            subject: productName,
          );
        } else {
          await Share.share(
            shareText,
            subject: productName,
          );
        }
      } else {
        await Share.share(
          shareText,
          subject: productName,
        );
      }
    } catch (e) {
      debugPrint('❌ Error sharing to Instagram: $e');
      if (mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
            content: Text('Could not open Instagram. Please install Instagram or try another option.'),
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 3),
      ),
    );
      }
    }
  }

  Future<void> _shareToMessage() async {
    try {
    final product = _product ?? widget.product;
      final shareText = _buildProductDetailsMessage();
      
      // Use SMS URL scheme (works for both SMS and iMessage)
      final encodedText = Uri.encodeComponent(shareText);
      final smsUrl = Uri.parse('sms:?body=$encodedText');
      
      if (await canLaunchUrl(smsUrl)) {
        await launchUrl(
          smsUrl,
          mode: LaunchMode.platformDefault,
        );
      } else {
        // If SMS URL doesn't work, try alternative format
        try {
          final altSmsUrl = Uri.parse('sms://?body=$encodedText');
          if (await canLaunchUrl(altSmsUrl)) {
            await launchUrl(
              altSmsUrl,
              mode: LaunchMode.platformDefault,
            );
          } else {
            throw Exception('SMS not available');
          }
        } catch (e) {
          // Fallback to native share which includes messaging apps with image
          final productName = product['name'] ?? 'Product';
          final imageUrl = product['image_url']?.toString() ?? product['image']?.toString();
          if (imageUrl != null && imageUrl.isNotEmpty) {
            final imageFile = await _downloadImageForSharing(imageUrl);
            if (imageFile != null) {
              await Share.shareXFiles(
                [imageFile],
                text: shareText,
                subject: productName,
              );
            } else {
              await Share.share(
                shareText,
                subject: productName,
              );
            }
          } else {
            await Share.share(
              shareText,
              subject: productName,
            );
          }
        }
      }
    } catch (e) {
      debugPrint('❌ Error sharing via Message: $e');
      // Fallback to native share with image
      try {
        final product = _product ?? widget.product;
        final productName = product['name'] ?? 'Product';
        final shareText = _buildProductDetailsMessage();
        final imageUrl = product['image_url']?.toString() ?? product['image']?.toString();
        if (imageUrl != null && imageUrl.isNotEmpty) {
          final imageFile = await _downloadImageForSharing(imageUrl);
          if (imageFile != null) {
            await Share.shareXFiles(
              [imageFile],
              text: shareText,
              subject: productName,
            );
          } else {
            await Share.share(
              shareText,
              subject: productName,
            );
          }
        } else {
          await Share.share(
            shareText,
            subject: productName,
          );
        }
      } catch (shareError) {
        if (mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
              content: Text('Could not open messaging app. Please install a messaging app or try another option.'),
        backgroundColor: Colors.orange,
              duration: const Duration(seconds: 3),
      ),
    );
        }
      }
    }
  }

  Future<void> _shareToNativeShare() async {
    try {
      final product = _product ?? widget.product;
      final productName = product['name'] ?? 'Product';
      final shareText = _buildProductDetailsMessage();
      
      // Get product image URL if available
      final imageUrl = product['image_url']?.toString() ?? product['image']?.toString();
      
      if (imageUrl != null && imageUrl.isNotEmpty) {
        // Download image and share with image
        final imageFile = await _downloadImageForSharing(imageUrl);
        if (imageFile != null) {
          await Share.shareXFiles(
            [imageFile],
            text: shareText,
            subject: productName,
          );
        } else {
          // Fallback to text only if image download fails
          await Share.share(
            shareText,
            subject: productName,
          );
        }
      } else {
        // Share text only with subject
        await Share.share(
          shareText,
          subject: productName,
        );
      }
    } catch (e) {
      debugPrint('❌ Error sharing: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error sharing: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }
  Widget _buildMerchantDetails() {
    if (_isLoadingMerchantDetails) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }

    if (_merchantDetails == null) {
      return const SizedBox.shrink();
    }

    final businessName = _merchantDetails!['business_name'];
    final ownerName = _merchantDetails!['owner_name'];
    final address = _merchantDetails!['address'];
    final businessType = _merchantDetails!['business_type'];
    final businessCategory = _merchantDetails!['business_category'];
    
    // Only show if we have at least business name or owner name
    if (businessName == null && ownerName == null) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1F1F1F),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade800),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.store, color: Color(0xFFD4AF37), size: 20),
              const SizedBox(width: 8),
              Text(
                'Merchant Details',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (businessName != null && businessName.isNotEmpty) ...[
            _buildMerchantDetailRow('Business Name', businessName),
            const SizedBox(height: 8),
          ],
          if (ownerName != null && ownerName.isNotEmpty) ...[
            _buildMerchantDetailRow('Owner Name', ownerName),
            const SizedBox(height: 8),
          ],
          if (businessType != null && businessType.isNotEmpty) ...[
            _buildMerchantDetailRow('Type', businessType),
            const SizedBox(height: 8),
          ],
          if (businessCategory != null && businessCategory.isNotEmpty) ...[
            _buildMerchantDetailRow('Category', businessCategory),
            const SizedBox(height: 8),
          ],
          if (address != null && address.isNotEmpty) ...[
            _buildMerchantDetailRow('Location', address),
            const SizedBox(height: 8),
          ],
          
          if (_merchantWebsiteUrl != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: InkWell(
                onTap: _openMerchantWebsite,
                child: Row(
                  children: [
                    const Icon(Icons.language, color: Colors.blue, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      'Visit Website',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: Colors.blue,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMerchantDetailRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 100,
          child: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 13,
              color: Colors.grey.shade400,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 13,
              color: Colors.white,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}
