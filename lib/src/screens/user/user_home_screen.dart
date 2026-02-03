import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:shared_preferences/shared_preferences.dart';
import '../../app_state.dart';
import '../../routes.dart';
import '../../data/supabase_service.dart';
import '../../services/notification_service.dart';
import '../../services/notification_popup_service.dart';
import '../../services/location_service.dart';
import '../../providers/cart_provider.dart';
import 'location_selection_screen.dart';

class UserHomeScreen extends StatefulWidget {
  const UserHomeScreen({super.key});

  @override
  State<UserHomeScreen> createState() => _UserHomeScreenState();
}

class _UserHomeScreenState extends State<UserHomeScreen> {
  int _currentIndex = 0;
  final TextEditingController _searchController = TextEditingController();
  bool _isQuickFilter = false;
  String _currentLocation = 'Home';
  String _locationSubtitle = 'Tap to select location';
  
  // Loan applications state
  List<Map<String, dynamic>> _userLoanApplications = [];
  bool _isLoadingLoans = false;
  final SupabaseService _supabaseService = SupabaseService();
  final LocationService _locationService = LocationService();
  
  // Track which loans have all documents uploaded
  Map<String, bool> _allDocumentsUploaded = {};
  
  // Track previous statuses to detect changes
  Map<String, String> _previousStatuses = {};
  
  // Merchant products state
  List<Map<String, dynamic>> _merchantProducts = [];
  bool _isLoadingProducts = false;
  
  // Wishlist state
  Set<String> _wishlistItems = <String>{};
  final ValueNotifier<Set<String>> _wishlistNotifier = ValueNotifier<Set<String>>(<String>{});
  
  // Notification state
  int _notificationCount = 0;
  
  // Profile picture state
  String? _avatarUrl;
  
  // Product filter state
  String _selectedCategory = 'All'; // All, Gold, Silver, Platinum, Diamond
  
  // Voice search state
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;
  String _lastWords = '';

  @override
  void initState() {
    super.initState();
    _initializeSpeech();
    _loadUserLoanApplications();
    _loadMerchantProducts();
    _loadNotificationCount();
    _loadDefaultAddress();
    _loadWishlistFromSupabase();
    _loadAvatarUrl();
    // Load cart items using CartProvider
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CartProvider>().loadCartItems();
      // Check for route arguments to switch tabs
      final routeArgs = ModalRoute.of(context)?.settings.arguments;
      if (routeArgs is Map<String, dynamic>) {
        final tabIndex = routeArgs['tabIndex'] as int?;
        if (tabIndex != null && tabIndex >= 0 && tabIndex < 5) {
          setState(() {
            _currentIndex = tabIndex;
          });
          // If switching to loans tab, reload loans
          if (tabIndex == 1) {
            _loadUserLoanApplications();
          }
        }
      }
    });
  }
  
  /// Load avatar URL from SharedPreferences cache
  Future<void> _loadAvatarUrl() async {
    try {
      final appUser = context.read<AppState>().currentUser;
      if (appUser != null) {
        final prefs = await SharedPreferences.getInstance();
        final cachedAvatarUrl = prefs.getString('avatar_url_${appUser.id}');
        if (mounted) {
          setState(() {
            _avatarUrl = cachedAvatarUrl;
          });
          debugPrint('📸 Loaded avatar URL from cache: $_avatarUrl');
        }
      }
    } catch (e) {
      debugPrint('❌ Error loading avatar URL from cache: $e');
    }
  }
  
  Future<void> _loadWishlistFromSupabase() async {
    try {
      final wishlistData = await _supabaseService.fetchUserWishlist();
      debugPrint('📦 Loaded ${wishlistData.length} wishlist items from Supabase');
      
      // Extract product IDs from wishlist data
      final productIds = wishlistData
          .where((item) => item['product_id'] != null)
          .map((item) => item['product_id'].toString())
          .toSet();
      
      if (mounted) {
        setState(() {
          _wishlistItems = productIds;
        });
        _wishlistNotifier.value = Set<String>.from(productIds);
      }
    } catch (e) {
      debugPrint('❌ Error loading wishlist from Supabase: $e');
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Refresh cart, location, wishlist, and avatar when user navigates back to this screen
    // Use post-frame callback to avoid setState during build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<CartProvider>().loadCartItems();
        _loadDefaultAddress();
        _loadWishlistFromSupabase().then((_) {
          // Force rebuild after wishlist reloads
          if (mounted) {
            setState(() {
              _wishlistItems = Set<String>.from(_wishlistItems);
            });
            _wishlistNotifier.value = Set<String>.from(_wishlistItems);
          }
        });
        _loadAvatarUrl(); // Reload avatar when screen becomes visible
        // Refresh document status for all loans when screen comes back into focus
        _refreshAllDocumentStatuses();
      }
    });
  }
  
  @override
  void didUpdateWidget(UserHomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Reload wishlist when widget updates to catch any changes
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadWishlistFromSupabase();
      }
    });
  }
  
  // Refresh document status for all accepted/approved loans
  Future<void> _refreshAllDocumentStatuses() async {
    // Only refresh if loans are already loaded
    if (_userLoanApplications.isEmpty) {
      return;
    }
    
    debugPrint('🔄 Refreshing document status for ${_userLoanApplications.length} loans');
    // Use Future.microtask to ensure this doesn't block the UI
    Future.microtask(() {
      for (var application in _userLoanApplications) {
        final status = application['status']?.toString().toLowerCase() ?? '';
        if (status == 'accepted' || status == 'approved' || 
            status == 'loan disbursed' || status == 'disbursed') {
          final loanId = application['id']?.toString() ?? '';
          if (loanId.isNotEmpty) {
            _checkAllDocumentsUploaded(loanId).then((allUploaded) {
              if (mounted) {
                setState(() {
                  final previousState = _allDocumentsUploaded[loanId] ?? false;
                  _allDocumentsUploaded[loanId] = allUploaded;
                  if (previousState != allUploaded) {
                    debugPrint('   ✅ Document status changed for loan $loanId: $previousState → $allUploaded');
                  }
                });
              }
            }).catchError((e) {
              debugPrint('❌ Error refreshing document status for loan $loanId: $e');
            });
          }
        }
      }
    });
  }

  // Initialize speech recognition
  Future<void> _initializeSpeech() async {
    bool available = await _speech.initialize(
      onError: (error) {
        debugPrint('Speech recognition error: $error');
        setState(() {
          _isListening = false;
        });
      },
      onStatus: (status) {
        debugPrint('Speech recognition status: $status');
        if (status == 'done' || status == 'notListening') {
          setState(() {
            _isListening = false;
          });
        }
      },
    );
    
    if (!available) {
      debugPrint('Speech recognition not available');
    }
  }

  // Start listening for voice input
  Future<void> _startListening() async {
    if (!_isListening) {
      bool available = await _speech.initialize();
      if (available) {
        setState(() {
          _isListening = true;
          _lastWords = '';
        });
        
        await _speech.listen(
          onResult: (result) {
            setState(() {
              _lastWords = result.recognizedWords;
              if (result.finalResult) {
                // When speech recognition is complete, update search field
                _searchController.text = _lastWords;
                _isListening = false;
              }
            });
          },
          listenFor: const Duration(seconds: 30),
          pauseFor: const Duration(seconds: 3),
          localeId: 'en_US',
          cancelOnError: true,
          partialResults: true,
        );
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Speech recognition is not available on this device'),
              duration: Duration(seconds: 2),
            ),
          );
        }
      }
    }
  }

  // Stop listening
  Future<void> _stopListening() async {
    if (_isListening) {
      await _speech.stop();
      setState(() {
        _isListening = false;
      });
    }
  }

  /// Check for status changes and show popups
  Future<void> _checkStatusChanges(List<Map<String, dynamic>> applications) async {
    for (var application in applications) {
      final loanId = application['id']?.toString() ?? '';
      final currentStatus = (application['status']?.toString() ?? '').toLowerCase();
      
      if (loanId.isEmpty) continue;
      
      final previousStatus = _previousStatuses[loanId]?.toLowerCase() ?? '';
      
      // Only show popup if status has changed and we have a previous status
      if (previousStatus.isNotEmpty && previousStatus != currentStatus) {
        final loanAmount = (application['loan_amount'] as num?)?.toDouble() ?? 0.0;
        
        // Show popup based on new status
        if (currentStatus == 'accepted' && previousStatus == 'pending') {
          // PENDING → ACCEPTED
          await NotificationPopupService.showApplicationAcceptedPopup(
            applicationId: loanId,
            loanAmount: loanAmount,
          );
        } else if (currentStatus == 'verified' && previousStatus == 'accepted') {
          // ACCEPTED → VERIFIED
          await NotificationPopupService.showApplicationVerifiedPopup(
            applicationId: loanId,
            loanAmount: loanAmount,
          );
        } else if ((currentStatus == 'loan disbursed' || currentStatus == 'loan_disbursed' || currentStatus == 'disbursed') && 
                   previousStatus == 'verified') {
          // VERIFIED → LOAN DISBURSED
          final productDeliveryDate = application['product_delivery_date']?.toString() ?? 
                                      application['delivery_date']?.toString();
          final loanDeliveryDate = application['loan_delivery_date']?.toString() ?? 
                                  application['disbursement_date']?.toString();
          
          await NotificationPopupService.showLoanDisbursedPopup(
            applicationId: loanId,
            loanAmount: loanAmount,
            productDeliveryDate: productDeliveryDate,
            loanDeliveryDate: loanDeliveryDate,
          );
        }
      }
      
      // Update previous status
      _previousStatuses[loanId] = currentStatus;
    }
  }

  @override
  void dispose() {
    _wishlistNotifier.dispose();
    _speech.stop();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadDefaultAddress() async {
    try {
      final defaultAddress = await _locationService.getDefaultAddress();
      if (defaultAddress != null && mounted) {
        // Build address string from available fields
        final line1 = defaultAddress['line1'] ?? '';
        final city = defaultAddress['city'] ?? '';
        final pinCode = defaultAddress['pin_code'] ?? '';
        final state = defaultAddress['state'] ?? '';
        
        // Build location title (use line1 or city as main title)
        final locationTitle = line1.isNotEmpty ? line1 : city;
        
        // Build location subtitle (city, pin code, state)
        final locationParts = [
          if (line1.isNotEmpty && city.isNotEmpty) city,
          if (pinCode.isNotEmpty) pinCode,
          if (state.isNotEmpty) state,
        ];
        final locationSubtitle = locationParts.isNotEmpty 
            ? locationParts.join(', ') 
            : 'Tap to select location';
        
        setState(() {
          _currentLocation = locationTitle;
          _locationSubtitle = locationSubtitle;
        });
      } else if (mounted) {
        // No default address found, use default values
        setState(() {
          _currentLocation = 'Home';
          _locationSubtitle = 'Tap to select location';
        });
      }
    } catch (e) {
      debugPrint('Error loading default address: $e');
      // On error, keep default values
      if (mounted) {
        setState(() {
          _currentLocation = 'Home';
          _locationSubtitle = 'Tap to select location';
        });
      }
    }
  }

  Future<void> _loadMerchantProducts() async {
    debugPrint('=== LOADING PRODUCTS FROM NEW SCHEMA ===');
    setState(() {
      _isLoadingProducts = true;
    });

    try {
      debugPrint('Calling fetchActiveProducts from new schema...');
      final products = await _supabaseService.fetchActiveProducts();
      debugPrint('✅ Received ${products.length} products from new schema');
      
      // Debug each product with new schema fields
      for (int i = 0; i < products.length; i++) {
        final product = products[i];
        debugPrint('📦 Product $i: ${product['name']} - Price: ${product['price']} - Active: ${product['is_active']}');
        debugPrint('   Merchant ID: ${product['merchant_id']} (type: ${product['merchant_id'].runtimeType})');
        if (product['purity'] != null) debugPrint('   Purity: ${product['purity']}');
        if (product['metal_type'] != null) debugPrint('   Metal: ${product['metal_type']}');
        if (product['gemstone'] != null) debugPrint('   Gemstone: ${product['gemstone']}');
        if (product['weight'] != null) debugPrint('   Weight: ${product['weight']}');
        if (product['stock_qty'] != null) debugPrint('   Stock Qty: ${product['stock_qty']}');
        if (product.containsKey('stock') && !product.containsKey('stock_qty')) {
          debugPrint('   ⚠️ WARNING: Product has old "stock" field but no "stock_qty" - may be old schema product!');
        }
      }
      
      setState(() {
        _merchantProducts = products;
      });
      debugPrint('✅ Successfully loaded ${products.length} products from new schema');
    } catch (e) {
      debugPrint('❌ Error loading products from new schema: $e');
      debugPrint('Error type: ${e.runtimeType}');
      
      // Set empty list - no fallback to old schema or sample data
      setState(() {
        _merchantProducts = [];
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Unable to load products. Please check your connection.'),
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      setState(() {
        _isLoadingProducts = false;
      });
      debugPrint('=== FINISHED LOADING PRODUCTS FROM NEW SCHEMA ===');
    }
  }

  Future<void> _loadUserLoanApplications() async {
    if (!mounted) return;
    
    setState(() {
      _isLoadingLoans = true;
    });

    try {
      final appState = Provider.of<AppState>(context, listen: false);
      final userId = appState.currentUser?.id;
      
      if (userId != null) {
        final applications = await _supabaseService.getUserLoanApplicationsById(userId);
        if (mounted) {
          // Check for status changes and show popups
          _checkStatusChanges(applications);
          
          // Update state immediately with applications to show status right away
          setState(() {
            _userLoanApplications = applications;
            _isLoadingLoans = false; // Set loading to false once data is loaded
          });
          
          // Initialize document statuses for accepted loans (synchronous, fast)
          for (var application in applications) {
            final loanId = application['id']?.toString() ?? '';
            final status = application['status']?.toString().toLowerCase() ?? '';
            
            if (loanId.isNotEmpty) {
              // For accepted/approved loans, initialize to false (show "Upload Documents" by default)
              if (status == 'accepted' || status == 'approved' || 
                  status == 'loan disbursed' || status == 'disbursed') {
                // Only initialize if not already set (avoid overwriting existing state)
                if (!_allDocumentsUploaded.containsKey(loanId)) {
                  _allDocumentsUploaded[loanId] = false;
                }
              }
            }
          }
          
          // Check document statuses in background (truly async, non-blocking)
          // Use Future.microtask to ensure UI is rendered first
          Future.microtask(() {
            for (var application in applications) {
              final loanId = application['id']?.toString() ?? '';
              final status = application['status']?.toString().toLowerCase() ?? '';
              
              if (loanId.isNotEmpty && 
                  (status == 'accepted' || status == 'approved' || 
                   status == 'loan disbursed' || status == 'disbursed')) {
                // Check asynchronously in background - doesn't block UI
                _checkAllDocumentsUploaded(loanId).then((allUploaded) {
                  if (mounted) {
                    setState(() {
                      _allDocumentsUploaded[loanId] = allUploaded;
                    });
                  }
                }).catchError((e) {
                  debugPrint('❌ Error checking documents for loan $loanId: $e');
                });
              }
            }
          });
          
          // Fetch missing product images for product loans (async, non-blocking)
          Future.microtask(() {
            for (var application in applications) {
              final isProductLoan = application['loan_type'] == 'product' || 
                                   application['product_id'] != null;
              final hasImage = application['product_image_url'] != null && 
                             application['product_image_url'].toString().isNotEmpty;
              
              if (isProductLoan && !hasImage && application['product_id'] != null) {
                _fetchProductImageForLoan(application['product_id'].toString()).then((imageUrl) {
                  if (imageUrl != null && imageUrl.isNotEmpty && mounted) {
                    setState(() {
                      final index = _userLoanApplications.indexWhere(
                        (app) => app['id'] == application['id']
                      );
                      if (index != -1) {
                        _userLoanApplications[index]['product_image_url'] = imageUrl;
                      }
                    });
                  }
                });
              }
            }
          });
        }
      } else {
        // If no user ID, still set loading to false
        if (mounted) {
          setState(() {
            _isLoadingLoans = false;
          });
        }
      }
    } catch (e) {
      debugPrint('Error loading user loan applications: $e');
      if (mounted) {
        setState(() {
          _isLoadingLoans = false; // Set loading to false on error
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingLoans = false;
        });
      }
    }
  }
  
  // Check if ALL documents (required + additional) are uploaded for a loan
  // CRITICAL: Button is hidden when ALL 9 documents are uploaded
  // Required documents: 5 (aadhaar, pan, salary_slip, bank_statement, passport_photo)
  // Additional documents: 4 (appraisal_slip, utility_bill, income_proof, address_proof)
  Future<bool> _checkAllDocumentsUploaded(String loanId) async {
    try {
      debugPrint('🔍 ========== CHECKING ALL DOCUMENTS FOR LOAN $loanId ==========');
      
      final documents = await _supabaseService.getLoanDocuments(loanId);
      
      debugPrint('📦 Total documents retrieved: ${documents.length}');
      
      // Required document types (5 documents - uploaded during application)
      final requiredTypes = ['aadhaar', 'pan', 'salary_slip', 'bank_statement', 'passport_photo'];
      
      // Additional document types (4 documents - uploaded after acceptance)
      final additionalTypes = ['appraisal_slip', 'utility_bill', 'income_proof', 'address_proof'];
      
      // All document types (9 total)
      final allRequiredTypes = [...requiredTypes, ...additionalTypes];
      
      // Extract document types from fetched documents, normalize to lowercase and trim
      // Use a Map to track the latest document of each type (in case of duplicates)
      final uploadedTypes = <String>{};
      final documentDetails = <String, String>{};
      final documentTypeMap = <String, Map<String, dynamic>>{};
      
      for (var doc in documents) {
        final docType = doc['document_type']?.toString().trim() ?? '';
        if (docType.isNotEmpty) {
          final normalizedType = docType.toLowerCase().trim();
          
          // Handle potential duplicates - keep the most recent one
          if (documentTypeMap.containsKey(normalizedType)) {
            final existingDoc = documentTypeMap[normalizedType];
            final existingDate = existingDoc?['uploaded_at']?.toString() ?? '';
            final newDate = doc['uploaded_at']?.toString() ?? '';
            
            // Keep the newer document
            if (newDate.isNotEmpty && (existingDate.isEmpty || newDate.compareTo(existingDate) > 0)) {
              documentTypeMap[normalizedType] = doc;
              debugPrint('   🔄 Updated document: $docType (newer version found)');
            }
          } else {
            documentTypeMap[normalizedType] = doc;
          }
          
          uploadedTypes.add(normalizedType);
          documentDetails[normalizedType] = docType; // Keep original for display
          debugPrint('   📄 Found document: $docType (normalized: $normalizedType)');
        } else {
          debugPrint('   ⚠️ Document with empty or null document_type: ${doc['id']}');
        }
      }
      
      // Log summary of found documents
      debugPrint('   📊 Summary: Found ${uploadedTypes.length} unique document types out of ${documents.length} total documents');
      
      // CRITICAL: Check if ALL required documents are uploaded
      final allRequiredUploaded = requiredTypes.every((type) => uploadedTypes.contains(type));
      final uploadedRequiredCount = requiredTypes.where((type) => uploadedTypes.contains(type)).length;
      
      // CRITICAL: Check if ALL additional documents are uploaded
      final allAdditionalUploaded = additionalTypes.every((type) => uploadedTypes.contains(type));
      final uploadedAdditionalCount = additionalTypes.where((type) => uploadedTypes.contains(type)).length;
      
      // CRITICAL: ALL documents uploaded = both required AND additional are complete
      final allDocumentsUploaded = allRequiredUploaded && allAdditionalUploaded;
      final totalUploaded = uploadedRequiredCount + uploadedAdditionalCount;
      
      // Detailed logging
      debugPrint('📋 Document check for loan $loanId:');
      debugPrint('   Required document types: $requiredTypes (${requiredTypes.length} total)');
      debugPrint('   Additional document types: $additionalTypes (${additionalTypes.length} total)');
      debugPrint('   All document types: $allRequiredTypes (${allRequiredTypes.length} total)');
      debugPrint('   All uploaded document types found: ${uploadedTypes.toList()}');
      debugPrint('');
      debugPrint('   REQUIRED DOCUMENTS:');
      for (var requiredType in requiredTypes) {
        final isPresent = uploadedTypes.contains(requiredType);
        final status = isPresent ? '✅' : '❌';
        debugPrint('   $status $requiredType: ${isPresent ? "FOUND" : "MISSING"}');
      }
      debugPrint('   Required documents: $uploadedRequiredCount out of ${requiredTypes.length}');
      debugPrint('   All required uploaded: $allRequiredUploaded');
      debugPrint('');
      debugPrint('   ADDITIONAL DOCUMENTS:');
      for (var additionalType in additionalTypes) {
        final isPresent = uploadedTypes.contains(additionalType);
        final status = isPresent ? '✅' : '❌';
        debugPrint('   $status $additionalType: ${isPresent ? "FOUND" : "MISSING"}');
      }
      debugPrint('   Additional documents: $uploadedAdditionalCount out of ${additionalTypes.length}');
      debugPrint('   All additional uploaded: $allAdditionalUploaded');
      debugPrint('');
      debugPrint('   TOTAL: $totalUploaded out of ${allRequiredTypes.length} documents uploaded');
      debugPrint('   All documents uploaded (required + additional): $allDocumentsUploaded');
      
      if (!allDocumentsUploaded) {
        final missingRequired = requiredTypes.where((type) => !uploadedTypes.contains(type)).toList();
        final missingAdditional = additionalTypes.where((type) => !uploadedTypes.contains(type)).toList();
        final allMissing = [...missingRequired, ...missingAdditional];
        debugPrint('   ❌ Missing documents: $allMissing');
        debugPrint('   → Will show "Upload Documents" button');
        debugPrint('');
        debugPrint('   🔍 DEBUGGING INFO:');
        debugPrint('   Expected types: $allRequiredTypes');
        debugPrint('   Found types: ${uploadedTypes.toList()}');
        debugPrint('   Missing required: $missingRequired');
        debugPrint('   Missing additional: $missingAdditional');
      } else {
        debugPrint('   ✅ ALL ${allRequiredTypes.length} documents uploaded (${requiredTypes.length} required + ${additionalTypes.length} additional)');
        debugPrint('   → Will hide button (all documents uploaded)');
        debugPrint('');
        debugPrint('   ✅ VERIFICATION:');
        debugPrint('   Required: $uploadedRequiredCount/${requiredTypes.length} ✅');
        debugPrint('   Additional: $uploadedAdditionalCount/${additionalTypes.length} ✅');
        debugPrint('   Total: $totalUploaded/${allRequiredTypes.length} ✅');
      }
      
      debugPrint('🔍 ========== END CHECK FOR LOAN $loanId ==========');
      
      // Return true ONLY when ALL 9 documents (5 required + 4 additional) are uploaded
      // This determines if the button should be hidden (true = hide button)
      // Return false if any document is missing (show "Upload Documents" button)
      return allDocumentsUploaded;
    } catch (e, stackTrace) {
      debugPrint('⚠️ Error checking documents for loan $loanId: $e');
      debugPrint('   Stack trace: $stackTrace');
      // On error, default to false (show "Upload Documents" button)
      return false;
    }
  }
  
  Future<String?> _fetchProductImageForLoan(String productId) async {
    try {
      // Use SupabaseService to fetch product
      final products = await _supabaseService.fetchActiveProducts();
      final product = products.firstWhere(
        (p) => p['id']?.toString() == productId,
        orElse: () => <String, dynamic>{},
      );
      
      if (product.isNotEmpty) {
        final imageUrl = product['image_url'] ?? product['image'];
        if (imageUrl != null && imageUrl.toString().isNotEmpty) {
          debugPrint('✅ Fetched product image for product_id $productId: $imageUrl');
          return imageUrl.toString();
        }
      }
    } catch (e) {
      debugPrint('⚠️ Error fetching product image for product_id $productId: $e');
    }
    return null;
  }

  // Wishlist methods
  Future<void> _clearWishlistState() async {
    setState(() {
      _wishlistItems.clear();
    });
    _wishlistNotifier.value = <String>{};
    debugPrint('✅ Wishlist state cleared in home screen');
  }

  Future<void> _toggleWishlist(String productId) async {
    debugPrint('=== TOGGLE WISHLIST DEBUG ===');
    debugPrint('Product ID: $productId');
    debugPrint('Current wishlist: $_wishlistItems');
    
    final isInWishlist = _wishlistItems.contains(productId);
    
    try {
      if (isInWishlist) {
        // Remove from wishlist
        await _supabaseService.removeFromWishlist(productId);
        setState(() {
          // Create new Set instance to ensure state change is detected
          _wishlistItems = Set<String>.from(_wishlistItems)..remove(productId);
        });
        _wishlistNotifier.value = Set<String>.from(_wishlistItems);
        debugPrint('Removed from wishlist. New wishlist: $_wishlistItems');
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Removed from wishlist'),
              backgroundColor: Colors.red,
            ),
          );
        }
      } else {
        // Add to wishlist - fetch product details
        final product = _merchantProducts.firstWhere(
          (p) => p['id']?.toString() == productId,
          orElse: () => <String, dynamic>{},
        );
        
        final productName = product['name']?.toString();
        final productPrice = product['price'];
        final productImageUrl = product['image_url']?.toString() ?? product['image']?.toString();
        
        await _supabaseService.addToWishlist(
          productId,
          productName: productName,
          productPrice: productPrice,
          productImageUrl: productImageUrl,
        );
        setState(() {
          // Create new Set instance to ensure state change is detected
          _wishlistItems = Set<String>.from(_wishlistItems)..add(productId);
        });
        _wishlistNotifier.value = Set<String>.from(_wishlistItems);
        debugPrint('Added to wishlist. New wishlist: $_wishlistItems');
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Added to wishlist'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
      
      // Notify product detail screen if it's open by triggering a rebuild
      // We do this by creating a new callback function reference
      // This will cause the product detail screen to check the updated state
      if (mounted) {
        // Force a rebuild of any open product detail screens by updating the callback
        // The product detail screen checks the callback in build method
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            // Trigger a rebuild by updating a dummy state
            // This ensures the product detail screen's build method runs again
            setState(() {
              // Just trigger rebuild - the wishlist state is already updated
            });
          }
        });
      }
    } catch (e) {
      debugPrint('❌ Error toggling wishlist: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating wishlist: $e'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
    
    debugPrint('=== END TOGGLE WISHLIST DEBUG ===');
  }

  bool _isInWishlist(String productId) {
    return _wishlistItems.contains(productId);
  }

  /// Syncs wishlist state from product detail screen without redundant database operations
  /// This is called when wishlist is toggled from product detail screen
  /// Updates home screen immediately for instant feedback
  Future<void> _syncWishlistStateFromProductDetail(String productId) async {
    // Ensure productId is converted to string for consistent comparison
    final productIdString = productId.toString().trim();
    
    if (productIdString.isEmpty) {
      debugPrint('❌ Empty product ID received in sync method');
      return;
    }
    
    debugPrint('🔄 _syncWishlistStateFromProductDetail called for: $productIdString');
    debugPrint('Mounted: $mounted');
    debugPrint('Current wishlist before sync: $_wishlistItems');
    
    // Immediately toggle the local state for instant UI update
    // Product detail screen already saved to Supabase, so we just sync the state
    final wasInWishlist = _wishlistItems.contains(productIdString);
    
    debugPrint('🔄 Syncing wishlist state from product detail.');
    debugPrint('Product ID: "$productIdString"');
    debugPrint('Current wishlist items: $_wishlistItems');
    debugPrint('Was in wishlist: $wasInWishlist');
    debugPrint('Will be in wishlist: ${!wasInWishlist}');
    
    // Immediately update UI - create a new Set to ensure setState detects the change
    final updatedWishlist = Set<String>.from(_wishlistItems);
    if (wasInWishlist) {
      updatedWishlist.remove(productIdString);
      debugPrint('✅ Immediately removed from local wishlist');
    } else {
      updatedWishlist.add(productIdString);
      debugPrint('✅ Immediately added to local wishlist');
    }
    
    // Update state immediately for instant UI feedback
    if (mounted) {
      setState(() {
        _wishlistItems = updatedWishlist;
      });
      _wishlistNotifier.value = Set<String>.from(updatedWishlist);
      debugPrint('✅ setState called immediately. Updated wishlist: $_wishlistItems');
    } else {
      // If not mounted, still update the state for when it becomes mounted
      _wishlistItems = updatedWishlist;
      _wishlistNotifier.value = Set<String>.from(updatedWishlist);
      debugPrint('⚠️ Not mounted, updated state directly: $_wishlistItems');
    }
    
    // Verify with Supabase after a short delay (optional verification)
    // This is just to ensure consistency, but we already updated the UI
    try {
      await Future.delayed(const Duration(milliseconds: 300));
      
      if (!mounted) {
        debugPrint('⚠️ Not mounted after delay, skipping Supabase verification');
        return;
      }
      
      // Fetch the actual current state from Supabase to verify
      final wishlistData = await _supabaseService.fetchUserWishlist();
      final isInWishlist = wishlistData.any((item) => 
        item['product_id']?.toString().trim() == productIdString
      );
      
      debugPrint('Supabase verification - Is in wishlist: $isInWishlist');
      debugPrint('Expected state (after toggle): ${!wasInWishlist}');
      
      // If the state doesn't match, correct it
      if (mounted && isInWishlist != !wasInWishlist) {
        debugPrint('⚠️ State mismatch detected. Correcting...');
        final correctedWishlist = Set<String>.from(_wishlistItems);
        if (isInWishlist) {
          correctedWishlist.add(productIdString);
        } else {
          correctedWishlist.remove(productIdString);
        }
        if (mounted) {
          setState(() {
            _wishlistItems = correctedWishlist;
          });
          debugPrint('Corrected wishlist: $_wishlistItems');
        }
      }
      
      debugPrint('✅ Final verified wishlist: $_wishlistItems');
    } catch (e) {
      debugPrint('❌ Error verifying wishlist state from Supabase: $e');
      // The immediate toggle above already updated the UI, so we keep that state
    }
  }

  // Cart methods
  Future<void> _addToCart(Map<String, dynamic> product) async {
    await context.read<CartProvider>().addToCart(product);
    
    // Show added to cart modal
    _showAddedToCartModal(product);
  }

  void _showAddedToCartModal(Map<String, dynamic> addedProduct) {
    // Get recommendations - exclude the product just added and take 2 random products
    final recommendations = _merchantProducts
        .where((p) => p['id'] != addedProduct['id'])
        .toList()
      ..shuffle();
    final recommendedProducts = recommendations.take(2).toList();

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
                // Payment/Offer Information Section
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1F1F1F), // Card background - dark theme
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2F2F2F), // Darker background
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Buy 2 or more and get 3% off. View products',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: const Color(0xFFBDBDBD), // Light grey text
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close, size: 18, color: Color(0xFFFFFFFF)),
                              onPressed: () {
                                Navigator.of(context).pop();
                              },
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Added to Cart Confirmation
                Container(
                  padding: const EdgeInsets.all(20),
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
                        child: addedProduct['image_url'] != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.network(
                                  addedProduct['image_url'],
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
                if (recommendedProducts.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pick up where you left off',
                          style: GoogleFonts.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFFFFFFFF), // White text
                          ),
                        ),
                        const SizedBox(height: 16),
                        // Product Recommendations
                        Row(
                          children: recommendedProducts.map((product) {
                            return Expanded(
                              child: Container(
                                margin: EdgeInsets.only(
                                  right: recommendedProducts.indexOf(product) == 0 ? 8 : 0,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1F1F1F), // Card background - dark theme
                                  border: Border.all(color: const Color(0xFF2F2F2F)), // Subtle border
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Product Image with discount badge
                                    Stack(
                                      children: [
                                    Container(
                                      width: double.infinity,
                                      height: 120,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF1F1F1F), // Card background - dark theme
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
                                                errorBuilder: (context, error, stackTrace) {
                                                  return Icon(Icons.image, color: Colors.grey.shade400);
                                                },
                                              ),
                                            )
                                          : Icon(Icons.image, color: const Color(0xFFBDBDBD)),
                                        ),
                                        // Discount badge overlay
                                        Builder(
                                          builder: (context) {
                                            final discountPerc = product['discount_perc'] ?? product['discount_percentage'] ?? 0.0;
                                            final discountPercValue = (discountPerc is num) ? discountPerc.toDouble() : (double.tryParse(discountPerc.toString()) ?? 0.0);
                                            
                                            if (discountPercValue > 0) {
                                              return Positioned(
                                                top: 6,
                                                right: 6,
                                                child: Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                                  decoration: BoxDecoration(
                                                    color: Colors.red,
                                                    borderRadius: BorderRadius.circular(10),
                                                  ),
                                                  child: Text(
                                                    '${discountPercValue.toStringAsFixed(2)}% OFF',
                                                    style: GoogleFonts.inter(
                                                      fontSize: 9,
                                                      fontWeight: FontWeight.bold,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                ),
                                              );
                                            }
                                            return const SizedBox.shrink();
                                          },
                                        ),
                                      ],
                                    ),
                                    // Product Details
                                    Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            (product['name']?.toString().length ?? 0) > 20
                                                ? '${product['name'].toString().substring(0, 20)}...'
                                                : product['name']?.toString() ?? 'Product',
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
                                              ...List.generate(3, (index) => Icon(
                                                Icons.star,
                                                size: 12,
                                                color: Colors.amber,
                                              )),
                                              Icon(Icons.star_half, size: 12, color: Colors.amber),
                                              Icon(Icons.star_outline, size: 12, color: const Color(0xFFBDBDBD)),
                                              const SizedBox(width: 4),
                                              Text(
                                                '${11 + recommendedProducts.indexOf(product) * 13}',
                                                style: GoogleFonts.inter(
                                                  fontSize: 11,
                                                  color: const Color(0xFFBDBDBD), // Light grey text
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          // Price with discount (matching product detail style)
                                          Builder(
                                            builder: (context) {
                                              final price = product['price'] ?? 0;
                                              final priceValue = (price is num) ? price.toDouble() : (double.tryParse(price.toString()) ?? 0.0);
                                              final discountPerc = product['discount_perc'] ?? product['discount_percentage'] ?? 0.0;
                                              final discountPercValue = (discountPerc is num) ? discountPerc.toDouble() : (double.tryParse(discountPerc.toString()) ?? 0.0);
                                              final originalPrice = discountPercValue > 0 
                                                  ? priceValue / (1 - (discountPercValue / 100))
                                                  : priceValue;
                                              final savings = discountPercValue > 0 && originalPrice > priceValue 
                                                  ? (originalPrice - priceValue) 
                                                  : 0.0;
                                              
                                              return Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                                  // Original price with strikethrough (if discount exists)
                                                  if (discountPercValue > 0 && originalPrice > priceValue) ...[
                                              Text(
                                                      '₹${_formatNumber(originalPrice)}',
                                                style: GoogleFonts.inter(
                                                        fontSize: 11,
                                                        fontWeight: FontWeight.normal,
                                                        color: const Color(0xFFBDBDBD),
                                                        decoration: TextDecoration.lineThrough,
                                                ),
                                              ),
                                                    const SizedBox(height: 2),
                                                    // Savings amount in green
                                                Text(
                                                      'Save ₹${_formatNumber(savings)}',
                                                  style: GoogleFonts.inter(
                                                        fontSize: 10,
                                                        fontWeight: FontWeight.w600,
                                                        color: Colors.green.shade400,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                  ],
                                                  // Discounted price (prominently displayed)
                                                  Text(
                                                    '₹${_formatNumber(priceValue)}',
                                                    style: GoogleFonts.inter(
                                                      fontSize: 14,
                                                      fontWeight: FontWeight.bold,
                                                      color: discountPercValue > 0 && originalPrice > priceValue
                                                          ? Colors.orange.shade700
                                                          : const Color(0xFFD4AF37), // Gold if no discount
                                                    ).copyWith(
                                                      fontFamilyFallback: const ['Noto Sans', 'Roboto', 'Arial'],
                                                  ),
                                                ),
                                              ],
                                              );
                                            },
                                          ),
                                          const SizedBox(height: 8),
                                          // Add to Cart Button
                                          SizedBox(
                                            width: double.infinity,
                                            child: ElevatedButton(
                                              onPressed: () {
                                                Navigator.of(context).pop();
                                                _addToCart(product);
                                              },
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: const Color(0xFFD4AF37), // Gold accent
                                                foregroundColor: const Color(0xFFFFFFFF),
                                                padding: const EdgeInsets.symmetric(vertical: 10),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius: BorderRadius.circular(8),
                                                ),
                                              ),
                                              child: Text(
                                                'Add to cart',
                                                style: GoogleFonts.inter(
                                                  fontSize: 12,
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
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ],

                // Close Button
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Flexible(
                        child: OutlinedButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                          },
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Color(0xFF2F2F2F)), // Dark border
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: Text(
                            'Continue Shopping',
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFFFFFFFF), // White text
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                            final cartProvider = context.read<CartProvider>();
                            Navigator.pushNamed(
                              context,
                              Routes.cart,
                              arguments: {
                                'cartItems': cartProvider.cartItems.toList(),
                                'onUpdateQuantity': (String productId, int quantity) {
                                  _updateCartQuantity(productId, quantity);
                                },
                                'onRemoveFromCart': (String productId) {
                                  _removeFromCart(productId);
                                },
                                'onClearCart': () {
                                  cartProvider.clearCart();
                                },
                              },
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFD4AF37), // Gold accent
                            foregroundColor: const Color(0xFFFFFFFF),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: Text(
                            'View Cart',
                            style: GoogleFonts.inter(
                              fontSize: 13,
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
      ),
    );
  }

  void _buyNow(Map<String, dynamic> product) {
    // Navigate directly to product detail screen for immediate purchase
    Navigator.pushNamed(
      context,
      Routes.productDetail,
      arguments: {
        'product': product,
        'onAddToCart': (Map<String, dynamic> product) {
          _addToCart(product);
        },
        'onToggleWishlist': (String productId) {
          // When called from product detail screen, sync the state immediately
          // Product detail already saved to Supabase, so we just update local state
          debugPrint('🔄 CALLBACK RECEIVED from product detail for product: $productId');
          debugPrint('🔄 Current wishlist before callback: $_wishlistItems');
          
          // Call sync immediately - this will update the UI right away
          _syncWishlistStateFromProductDetail(productId);
        },
        'isInWishlist': (String productId) {
          return _isInWishlist(productId);
        },
        'buyNowMode': true, // Flag to indicate this is a direct purchase
      },
    );
  }

  Future<void> _removeFromCart(String productId) async {
    await context.read<CartProvider>().removeFromCart(productId);
  }

  Future<void> _updateCartQuantity(String productId, int quantity) async {
    await context.read<CartProvider>().updateCartQuantity(productId, quantity);
  }

  Future<void> _loadNotificationCount() async {
    try {
      final count = await NotificationService.getUnreadCount();
      setState(() {
        _notificationCount = count;
      });
    } catch (e) {
      debugPrint('Error loading notification count: $e');
    }
  }


  void _showCartDialog() {
    final cartProvider = context.read<CartProvider>();
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
            'Shopping Cart',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: cartProvider.cartItems.isEmpty
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.shopping_cart_outlined,
                        size: 48,
                        color: Colors.grey.shade400,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Your cart is empty',
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ...cartProvider.cartItems.map((item) => _buildCartItem(item)),
                      const SizedBox(height: 16),
                      const Divider(),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Total: ₹${_formatNumber(_getCartTotal(cartProvider.cartItems))}',
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          ElevatedButton(
                            onPressed: () {
                              Navigator.pop(context);
                              // Navigate to checkout
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.orange.shade600,
                              foregroundColor: const Color(0xFFFFFFFF),
                            ),
                            child: Text('Checkout', style: GoogleFonts.inter()),
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Close', style: GoogleFonts.inter()),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCartItem(Map<String, dynamic> item) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.network(
              item['image_url'] ?? '',
              width: 50,
              height: 50,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(
                width: 50,
                height: 50,
                color: Colors.grey.shade300,
                child: const Icon(Icons.image, color: Colors.grey),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item['name'] ?? '',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '₹${_formatNumber(item['price'])}',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: Colors.green.shade600,
                  ),
                ),
              ],
            ),
          ),
          Row(
            children: [
              IconButton(
                onPressed: () => _updateCartQuantity(item['id'], (item['quantity'] ?? 1) - 1),
                icon: const Icon(Icons.remove, size: 16),
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
              Text(
                '${item['quantity'] ?? 1}',
                style: GoogleFonts.inter(fontSize: 14),
              ),
              IconButton(
                onPressed: () => _updateCartQuantity(item['id'], (item['quantity'] ?? 1) + 1),
                icon: const Icon(Icons.add, size: 16),
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
            ],
          ),
        ],
      ),
    );
  }

  double _getCartTotal(List<Map<String, dynamic>> cartItems) {
    return cartItems.fold(0.0, (sum, item) => sum + (item['price'] * (item['quantity'] ?? 1)));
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


  final List<Map<String, dynamic>> _offers = [
    {
      'title': 'Instant Gold Loan',
      'icon': Icons.account_balance,
      'color': Colors.orange,
    },
    {
      'title': 'Quick Approval',
      'icon': Icons.flash_on,
      'color': Colors.amber,
    },
    {
      'title': 'Low Interest Rate',
      'icon': Icons.trending_down,
      'color': Colors.green,
    },
    {
      'title': 'Secure Process',
      'icon': Icons.security,
      'color': const Color(0xFFD4AF37),
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: _currentIndex == 1 ? _buildLoansTab() : _buildHomeContent(),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomNavigationBar(),
    );
  }

  Widget _buildHomeContent() {
    return SingleChildScrollView(
      child: Column(
        children: [
          const SizedBox(height: 20),
          _buildPromotionalBanner(),
          const SizedBox(height: 20),
          _buildLoanServiceCards(),
          const SizedBox(height: 20),
          _buildCategoryFilters(),
          const SizedBox(height: 20),
          _buildProductsSection(),
          const SizedBox(height: 100), // Space for bottom nav
        ],
      ),
    );
  }

  Widget _buildLoansTab() {
    // Filter transactions based on search query
    final searchQuery = _searchController.text.toLowerCase().trim();
    final filteredTransactions = searchQuery.isEmpty
        ? _userLoanApplications
        : _userLoanApplications.where((application) {
            final productName = (application['product_name'] ?? '').toString().toLowerCase();
            return productName.contains(searchQuery);
          }).toList();
    
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () {
                  setState(() {
                    _currentIndex = 0; // Switch to Home tab
                  });
                },
                icon: const Icon(Icons.arrow_back),
                color: const Color(0xFFFFFFFF),
              ),
              Expanded(
                child: Text(
                  'My Transactions',
                  style: GoogleFonts.inter(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFFFFFFF),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Track your transactions and their status',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: const Color(0xFFBDBDBD),
            ),
          ),
          const SizedBox(height: 20),
          if (_isLoadingLoans)
            const Center(child: CircularProgressIndicator())
          else if (_userLoanApplications.isEmpty)
            Expanded(child: _buildEmptyLoansState())
          else if (filteredTransactions.isEmpty && searchQuery.isNotEmpty)
            Expanded(
              child: Center(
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
                      'No transactions found',
                      style: GoogleFonts.inter(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFFFFFFF),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Try searching with a different product name',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: const Color(0xFFBDBDBD),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          else
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadUserLoanApplications,
                child: ListView.builder(
                  itemCount: filteredTransactions.length,
                  itemBuilder: (context, index) {
                    final application = filteredTransactions[index];
                    return _buildLoanApplicationCard(application);
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyLoansState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.description_outlined,
            size: 80,
            color: const Color(0xFFBDBDBD),
          ),
          const SizedBox(height: 16),
          Text(
            'No Transactions',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: const Color(0xFFFFFFFF),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'No transactions yet.',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: const Color(0xFFBDBDBD),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildLoanApplicationCard(Map<String, dynamic> application) {
    final status = application['status'] ?? 'pending';
    final statusColor = _getStatusColor(status);
    final statusIcon = _getStatusIcon(status);
    final displayStatus = _getDisplayStatus(status);
    
    // Check if it's a product loan - ONLY if loan_type is explicitly 'product'
    // Loans from product_loans table have loan_type='product', loans from loans table have loan_type='general'
    final isProductLoan = application['loan_type'] == 'product';
    
    // Additional check: if product_id exists, it's definitely a product loan
    if (!isProductLoan && application['product_id'] != null) {
      debugPrint('⚠️ Warning: Found product_id but loan_type is not "product"');
    }
    
    // Get product image URL from multiple possible sources
    dynamic productImageUrl = application['product_image_url'] ?? 
                             application['product_image'] ??
                             application['image_url'];
    
    // If no image URL but we have product_id, try to fetch from products table
    if (isProductLoan && (productImageUrl == null || productImageUrl.toString().isEmpty)) {
      // Try to get image from joined products data
      if (application['products'] != null) {
        final products = application['products'];
        if (products is List && products.isNotEmpty) {
          final productData = products[0] as Map<String, dynamic>?;
          productImageUrl = productData?['image_url'] ?? productData?['image'];
        } else if (products is Map) {
          productImageUrl = (products as Map<String, dynamic>)['image_url'] ?? 
                           (products as Map<String, dynamic>)['image'];
        }
      }
      
      // Note: Product images are fetched when loading loans, not during build
    }
    
    debugPrint('🔍 Product Loan Debug:');
    debugPrint('  - isProductLoan: $isProductLoan');
    debugPrint('  - product_name: ${application['product_name']}');
    debugPrint('  - product_id: ${application['product_id']}');
    debugPrint('  - loan_type: ${application['loan_type']}');
    debugPrint('  - product_image_url: $productImageUrl');
    debugPrint('  - All application keys: ${application.keys.toList()}');
    
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Product image for product loans - always show placeholder if product loan
              if (isProductLoan)
                Container(
                  width: 60,
                  height: 60,
                  margin: const EdgeInsets.only(right: 12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF2F2F2F)),
                    color: const Color(0xFF1F1F1F),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: (productImageUrl != null && productImageUrl.toString().isNotEmpty)
                        ? Image.network(
                            productImageUrl.toString(),
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                color: const Color(0xFF1F1F1F),
                                child: const Icon(Icons.shopping_bag, size: 24, color: Color(0xFFBDBDBD)),
                              );
                            },
                            loadingBuilder: (context, child, loadingProgress) {
                              if (loadingProgress == null) return child;
                              return Container(
                                color: const Color(0xFF1F1F1F),
                                child: const Center(
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                ),
                              );
                            },
                          )
                        : Container(
                            color: const Color(0xFF1F1F1F),
                            child: const Icon(Icons.shopping_bag, size: 24, color: Color(0xFFBDBDBD)),
                          ),
                  ),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            application['product_name'] ?? 'Loan Application',
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFFFFFFF), // White text
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: statusColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: statusColor.withOpacity(0.3)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(statusIcon, size: 12, color: statusColor),
                              const SizedBox(width: 4),
                              Text(
                                displayStatus,
                                style: GoogleFonts.inter(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: statusColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (isProductLoan)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1F1F1F),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'Product Purchase',
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFFE5C158),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.money, size: 16, color: const Color(0xFFBDBDBD)),
              const SizedBox(width: 8),
              Text(
                'Amount: ₹${_formatNumber(application['loan_amount'] ?? 0)}',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: const Color(0xFFBDBDBD), // Light grey text
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.schedule, size: 16, color: const Color(0xFFBDBDBD)),
              const SizedBox(width: 8),
              Text(
                'Tenure: ${application['tenure_months'] ?? application['tenure'] ?? 0} months',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: const Color(0xFFBDBDBD), // Light grey text
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.calendar_today, size: 16, color: const Color(0xFFBDBDBD)),
              const SizedBox(width: 8),
              Text(
                'Applied: ${_formatDate(application['created_at'])}',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: const Color(0xFFBDBDBD), // Light grey text
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Track button - always visible
          GestureDetector(
            onTap: () {
              Navigator.pushNamed(
                context,
                Routes.loanApplicationTracking,
                arguments: {
                  'application': application,
                },
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFD4AF37).withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: const Color(0xFFD4AF37),
                  width: 1.5,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.track_changes,
                    size: 16,
                    color: Color(0xFFD4AF37),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Track Application',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFD4AF37),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Show button for accepted or approved loans
          // CRITICAL: Show "Upload Documents" when accepted, "View Documents" only when ALL documents uploaded
          if (status.toLowerCase() == 'accepted' || 
              status.toLowerCase() == 'approved' ||
              status.toLowerCase() == 'loan disbursed' ||
              status.toLowerCase() == 'disbursed') ...[
            const SizedBox(height: 16),
            Builder(
              builder: (context) {
                final loanId = application['id']?.toString() ?? '';
                // CRITICAL: Default to false (show "Upload Documents") for accepted applications
                // Hide button when all documents (required + additional) are uploaded
                final allUploaded = _allDocumentsUploaded[loanId] ?? false;
                
                debugPrint('🔍 Button check for loan $loanId:');
                debugPrint('   Status: ${application['status']}');
                debugPrint('   All uploaded flag: $allUploaded');
                debugPrint('   Will show: ${allUploaded ? "No button (all documents uploaded)" : "Upload Documents"}');
                
                // CRITICAL: Hide button when ALL documents (required + additional) are uploaded
                // Default behavior for accepted applications is to show "Upload Documents"
                if (allUploaded) {
                  // All documents uploaded - hide the button completely
                  return const SizedBox.shrink();
                } else {
                  // Not all documents uploaded - show "Upload Documents" button (allows upload)
                  return SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pushNamed(
                          context,
                          Routes.loanDocumentUpload,
                          arguments: {
                            'loanApplication': application,
                          },
                        ).then((success) {
                          // Refresh loans if documents were uploaded successfully
                          if (success == true) {
                            // Also refresh the full loan list first
                            _loadUserLoanApplications();
                            
                            // Re-check document status after upload with increased delay
                            // to ensure database transaction is fully committed
                            final loanId = application['id']?.toString() ?? '';
                            if (loanId.isNotEmpty) {
                              debugPrint('🔄 Re-checking documents after upload for loan $loanId');
                              // Increased delay to ensure database is fully updated
                              // Use retry mechanism with exponential backoff
                              Future.delayed(const Duration(milliseconds: 1500), () async {
                                bool allUploaded = false;
                                int retryCount = 0;
                                const maxRetries = 3;
                                
                                while (retryCount < maxRetries && !allUploaded) {
                                  try {
                                    allUploaded = await _checkAllDocumentsUploaded(loanId);
                                    if (allUploaded) {
                                      break; // Success, exit retry loop
                                    }
                                    retryCount++;
                                    if (retryCount < maxRetries) {
                                      debugPrint('   ⏳ Retry $retryCount/$maxRetries: Waiting before next check...');
                                      await Future.delayed(Duration(milliseconds: 1000 * retryCount));
                                    }
                                  } catch (e) {
                                    debugPrint('   ❌ Error on retry $retryCount: $e');
                                    retryCount++;
                                    if (retryCount < maxRetries) {
                                      await Future.delayed(Duration(milliseconds: 1000 * retryCount));
                                    }
                                  }
                                }
                                
                                if (mounted) {
                                  setState(() {
                                    final previousState = _allDocumentsUploaded[loanId] ?? false;
                                    _allDocumentsUploaded[loanId] = allUploaded;
                                    debugPrint('   ✅ Final button state: $previousState → $allUploaded');
                                    debugPrint('   → Button will show: ${allUploaded ? "Hidden (all documents uploaded)" : "Upload Documents"}');
                                  });
                                  // Force a rebuild to ensure UI updates
                                  if (mounted) {
                                    setState(() {});
                                  }
                                }
                              });
                            }
                          }
                        });
                      },
                      icon: const Icon(Icons.upload_file, size: 18),
                      label: Text(
                        'Upload Documents',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFD4AF37),
                        foregroundColor: const Color(0xFFFFFFFF),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  );
                }
              },
            ),
          ],
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
      case 'loan disbursed':
      case 'disbursed':
        return Colors.green;
      case 'rejected':
      case 'declined':
        return Colors.red;
      case 'pending':
      case 'processing':
        return Colors.orange;
      case 'accepted':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
      case 'loan disbursed':
      case 'disbursed':
        return Icons.check_circle;
      case 'rejected':
      case 'declined':
        return Icons.cancel;
      case 'pending':
      case 'processing':
        return Icons.schedule;
      case 'accepted':
        return Icons.check_circle_outline;
      default:
        return Icons.help;
    }
  }
  
  String _getDisplayStatus(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
      case 'disbursed':
        return 'LOAN DISBURSED';
      case 'rejected':
      case 'declined':
        return 'REJECTED';
      case 'pending':
      case 'processing':
        return 'PENDING';
      case 'accepted':
        return 'ACCEPTED';
      default:
        return status.toUpperCase();
    }
  }

  String _formatDate(String? dateString) {
    if (dateString == null) return 'Unknown';
    try {
      final date = DateTime.parse(dateString);
      return '${date.day}/${date.month}/${date.year}';
    } catch (e) {
      return 'Unknown';
    }
  }

  Widget _buildHeader() {
    // Hide location, notification, and profile on loans tab (index 1)
    final bool showLocationAndIcons = _currentIndex != 1;
    
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFFD4AF37),
            const Color(0xFFB8941F),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0xFFD4AF37).withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Location selector bar - only show on home tab
          if (showLocationAndIcons)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFE5C158),
              borderRadius: BorderRadius.circular(8),
            ),
            child: GestureDetector(
              onTap: _showLocationOptions,
              child: Row(
                children: [
                  Icon(
                    Icons.location_on,
                    color: const Color(0xFFFFFFFF),
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _currentLocation,
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFFFFFFFF),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          _locationSubtitle,
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            color: const Color(0xFFFFFFFF),
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      // Notification icon
                      GestureDetector(
                        onTap: () {
                          Navigator.pushNamed(context, Routes.notifications).then((_) {
                            _loadNotificationCount(); // Refresh count when returning
                          });
                        },
                        child: Stack(
                          children: [
                            Icon(
                              Icons.notifications_outlined,
                              color: const Color(0xFFFFFFFF),
                              size: 24,
                            ),
                            if (_notificationCount > 0)
                              Positioned(
                                right: 0,
                                top: 0,
                                child: Container(
                                  padding: const EdgeInsets.all(2),
                                  decoration: BoxDecoration(
                                    color: Colors.red,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  constraints: const BoxConstraints(
                                    minWidth: 16,
                                    minHeight: 16,
                                  ),
                                  child: Text(
                                    '$_notificationCount',
                                    style: GoogleFonts.inter(
                                      color: const Color(0xFFFFFFFF),
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      // Profile picture/icon
                      GestureDetector(
                        onTap: () {
                          Navigator.pushNamed(context, Routes.profile).then((_) {
                            // Reload avatar when returning from profile screen
                            _loadAvatarUrl();
                          });
                        },
                        child: _avatarUrl != null && _avatarUrl!.isNotEmpty
                            ? ClipOval(
                                child: Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: const Color(0xFFFFFFFF),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Image.network(
                                    _avatarUrl!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) {
                                      return Icon(
                                        Icons.person,
                                        color: const Color(0xFFFFFFFF),
                                        size: 24,
                                      );
                                    },
                                    loadingBuilder: (context, child, loadingProgress) {
                                      if (loadingProgress == null) return child;
                                      return SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          value: loadingProgress.expectedTotalBytes != null
                                              ? loadingProgress.cumulativeBytesLoaded /
                                                  loadingProgress.expectedTotalBytes!
                                              : null,
                                          color: const Color(0xFFFFFFFF),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              )
                            : Icon(
                                Icons.person,
                                color: const Color(0xFFFFFFFF),
                                size: 24,
                              ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (showLocationAndIcons) const SizedBox(height: 12),
          // Search bar
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFFFFFFF),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (value) {
                setState(() {
                  // Trigger rebuild to filter products (Home tab) or transactions (Transactions tab) based on search
                });
              },
              decoration: InputDecoration(
                hintText: _currentIndex == 1 
                    ? 'Search transactions...' 
                    : 'Search for the products',
                hintStyle: GoogleFonts.inter(
                  color: Colors.grey.shade500,
                  fontSize: 13,
                ),
                prefixIcon: Icon(
                  Icons.search,
                  color: Colors.grey.shade500,
                  size: 18,
                ),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(
                          Icons.clear,
                          color: Colors.grey.shade500,
                          size: 18,
                        ),
                        onPressed: () {
                          setState(() {
                            _searchController.clear();
                          });
                        },
                      )
                    : IconButton(
                        icon: Icon(
                          _isListening ? Icons.mic : Icons.mic_none,
                          color: _isListening ? Colors.red : Colors.grey.shade500,
                          size: 18,
                        ),
                        onPressed: () {
                          if (_isListening) {
                            _stopListening();
                          } else {
                            _startListening();
                          }
                        },
                      ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
          ),
        ],
      ),
    );
  }


  Widget _buildPromotionalBanner() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Color(0xFFD4AF37).withOpacity(0.2),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            // Background image with error handling
            Positioned.fill(
              child: Image.asset(
                'assets/images/tanjore_temple.jpg',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  // Log error for debugging
                  debugPrint('❌ Error loading tanjore_temple.jpg: $error');
                  // If image doesn't exist, show gradient background
                  return Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          const Color(0xFFB8941F),
                          const Color(0xFFD4AF37),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            // Dark overlay for text readability
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.4),
                ),
              ),
            ),
            // Gold gradient overlay
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      const Color(0xFFB8941F).withOpacity(0.8),
                      const Color(0xFFD4AF37).withOpacity(0.8),
                    ],
                  ),
                ),
              ),
            ),
            // Content
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Be Finance Ready',
                  style: GoogleFonts.inter(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFFFFFFF),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Instant transactions & quick approvals',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: Color(0xFFFFFFFF).withOpacity(0.7),
                  ),
                ),
                const SizedBox(height: 12),
                GestureDetector(
                  onTap: () {
                    Navigator.pushNamed(
                      context,
                      Routes.loanApplication,
                      arguments: {
                        'loanType': 'General',
                        'applicationType': 'user_application',
                      },
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFFFF),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'APPLY NOW',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFFE5C158),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          // Wallet icon
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: Color(0xFFD4AF37).withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.account_balance_wallet,
              color: const Color(0xFFFFFFFF),
              size: 30,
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

  Widget _buildLoanServiceCards() {
    return Container(
      height: 140,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          // Gold Credits Card
          Expanded(
            child: GestureDetector(
              onTap: () {
                Navigator.pushNamed(
                  context,
                  Routes.loanApplication,
                  arguments: {
                    'loanType': 'Gold',
                    'applicationType': 'user_application',
                  },
                );
              },
              child: Container(
                height: 140,
                margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.orange.withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    children: [
                    // Gold jewellery image as background
                    Positioned.fill(
                      child: Image.asset(
                        'assets/images/gold_jewelry.jpg',
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          debugPrint('Gold jewellery image error: $error');
                          // Fallback to gradient if image not found
                          return Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Colors.orange.shade400,
                                  Colors.orange.shade600,
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    // Dark overlay for better text readability
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withOpacity(0.3),
                            Colors.black.withOpacity(0.6),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    // Content on top
                    Positioned(
                      top: 12,
                      right: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFFFF),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'NEW',
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.orange.shade700,
                          ),
                        ),
                      ),
                    ),
                    // Text content at bottom
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 16,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'GOLD CREDITS',
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFFFFFFF),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'INSTANT APPROVAL',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: Color(0xFFFFFFFF).withOpacity(0.7),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'UP TO ₹5 LAKH',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFFFFFFF),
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
          ),
          // Silver Credits Card
          Expanded(
            child: GestureDetector(
              onTap: () {
                Navigator.pushNamed(
                  context,
                  Routes.loanApplication,
                  arguments: {
                    'loanType': 'Silver',
                    'applicationType': 'user_application',
                  },
                );
              },
              child: Container(
                height: 140,
                margin: const EdgeInsets.only(left: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    children: [
                      // Silver jewellery image as background
                      Positioned.fill(
                        child: Image.asset(
                          'assets/images/silver_jewelry.jpg',
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            debugPrint('Silver jewellery image error: $error');
                            // Fallback to gradient if image not found
                            return Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Colors.grey.shade400,
                                    Colors.grey.shade600,
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      // Dark overlay for better text readability
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withOpacity(0.3),
                              Colors.black.withOpacity(0.6),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      // Content on top
                      Positioned(
                        top: 12,
                        right: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFFFF),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'NEW',
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ),
                      ),
                      // Text content at bottom
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 16,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'SILVER CREDITS',
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFFFFFFFF),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'INSTANT APPROVAL',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: Color(0xFFFFFFFF).withOpacity(0.7),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'UP TO ₹10 LAKH',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFFFFFFFF),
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
          ),
        ],
      ),
    );
  }


  Widget _buildCategoryFilters() {
    final categories = ['All', 'Gold', 'Silver', 'Platinum', 'Diamond'];
    
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      height: 36,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        itemBuilder: (context, index) {
          final category = categories[index];
          final isSelected = _selectedCategory == category;
          
          return GestureDetector(
            onTap: () {
              setState(() {
                _selectedCategory = category;
              });
            },
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFFD4AF37) : const Color(0xFF1F1F1F),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isSelected ? const Color(0xFFD4AF37) : const Color(0xFF2F2F2F),
                  width: 1.5,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: Color(0xFFD4AF37).withOpacity(0.3),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.3),
                          blurRadius: 3,
                          offset: const Offset(0, 1),
                        ),
                      ],
              ),
              child: Center(
                child: Text(
                  category,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected ? const Color(0xFFFFFFFF) : const Color(0xFFBDBDBD),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  List<Map<String, dynamic>> _getFilteredProducts() {
    String searchQuery = _searchController.text.toLowerCase().trim();
    
    // First filter by category
    List<Map<String, dynamic>> categoryFiltered = _merchantProducts;
    
    if (_selectedCategory != 'All') {
      categoryFiltered = _merchantProducts.where((product) {
      final metalType = (product['metal_type'] ?? '').toString().toLowerCase();
      final category = (product['category'] ?? '').toString().toLowerCase();
      final name = (product['name'] ?? '').toString().toLowerCase();
      final description = (product['description'] ?? '').toString().toLowerCase();
      final selectedCategoryLower = _selectedCategory.toLowerCase();
      
      // Check if the selected category matches metal_type, category, name, or description
      return metalType.contains(selectedCategoryLower) || 
             category.contains(selectedCategoryLower) ||
             name.contains(selectedCategoryLower) ||
             description.contains(selectedCategoryLower);
      }).toList();
    }
    
    // Then filter by search query if there is one
    if (searchQuery.isEmpty) {
      return categoryFiltered;
    }
    
    return categoryFiltered.where((product) {
      final name = (product['name'] ?? '').toString().toLowerCase();
      final description = (product['description'] ?? '').toString().toLowerCase();
      final metalType = (product['metal_type'] ?? '').toString().toLowerCase();
      final category = (product['category'] ?? '').toString().toLowerCase();
      final gemstone = (product['gemstone'] ?? '').toString().toLowerCase();
      final purity = (product['purity'] ?? '').toString().toLowerCase();
      
      // Search in name, description, metal_type, category, gemstone, and purity
      return name.contains(searchQuery) ||
             description.contains(searchQuery) ||
             metalType.contains(searchQuery) ||
             category.contains(searchQuery) ||
             gemstone.contains(searchQuery) ||
             purity.contains(searchQuery);
    }).toList();
  }

  Widget _buildProductsSection() {
    if (_isLoadingProducts) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
        height: 200,
        child: const Center(
          child: CircularProgressIndicator(),
      ),
    );
  }

    final filteredProducts = _getFilteredProducts();
    final String searchQuery = _searchController.text.trim();

    if (filteredProducts.isEmpty) {
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        constraints: const BoxConstraints(minHeight: 200),
        child: Center(
          child: SingleChildScrollView(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  searchQuery.isNotEmpty ? Icons.search_off : Icons.inventory_2_outlined,
                  size: 48,
                  color: Colors.grey.shade400,
                ),
                const SizedBox(height: 12),
                Text(
                  searchQuery.isNotEmpty
                      ? 'No Products Found'
                      : (_selectedCategory == 'All' 
                      ? 'No Products Available'
                          : 'No $_selectedCategory Products'),
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    searchQuery.isNotEmpty
                        ? 'No products found matching "$searchQuery".\nTry searching with different keywords or clear your search.'
                        : (_selectedCategory == 'All'
                        ? 'No products found in the database.\nAdd products using the merchant panel or run ADD_TEST_PRODUCTS.sql in Supabase.'
                            : 'No $_selectedCategory products available.\nTry selecting a different category.'),
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: Colors.grey.shade500,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: GridView.builder(
        key: ValueKey('products_${_wishlistItems.length}_${filteredProducts.length}'),
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.72,
        ),
        itemCount: filteredProducts.length,
        itemBuilder: (context, index) {
          final product = filteredProducts[index];
          // Use product ID and wishlist state as key to ensure proper rebuilds
          final productId = product['id']?.toString() ?? '';
          final isWishlisted = productId.isNotEmpty && _wishlistItems.contains(productId);
          return KeyedSubtree(
            key: ValueKey('product_${productId}_wishlist_$isWishlisted'),
            child: _buildProductCard(product),
          );
        },
      ),
    );
  }

  Widget _buildProductCard(Map<String, dynamic> product) {
    final price = product['price'] ?? 0;
    final priceValue = (price is num) ? price.toDouble() : (double.tryParse(price.toString()) ?? 0.0);
    
    // Try multiple field name variations for discount
    final discountPerc = product['discount_perc'] ?? 
                         product['discount_percentage'] ?? 
                         product['discount_percent'] ?? 
                         0.0;
    final discountPercValue = (discountPerc is num) 
        ? discountPerc.toDouble() 
        : (double.tryParse(discountPerc.toString()) ?? 0.0);
    
    // Debug: Log discount info for each product
    debugPrint('🏠 Home Screen Product Card: ${product['name']}');
    debugPrint('   Price: $priceValue');
    debugPrint('   Discount % (raw): $discountPerc');
    debugPrint('   Discount % (parsed): $discountPercValue');
    debugPrint('   Has discount: ${discountPercValue > 0}');
    debugPrint('   Product keys: ${product.keys.toList()}');
    
    final originalPrice = discountPercValue > 0 
        ? priceValue / (1 - (discountPercValue / 100))
        : priceValue;
    final formattedPrice = '₹${_formatNumber(priceValue)}';
    final formattedOriginalPrice = '₹${_formatNumber(originalPrice)}';
    final imageUrl = product['image_url'] ?? product['image'];
    
    return GestureDetector(
      onTap: () async {
        final result = await Navigator.pushNamed(
          context,
          Routes.productDetail,
          arguments: {
            'product': product,
            'onAddToCart': (Map<String, dynamic> product) {
              _addToCart(product);
            },
            'onToggleWishlist': (String productId) {
              // When called from product detail screen, sync the state immediately
              // Product detail already saved to Supabase, so we just update local state
              debugPrint('🔄 CALLBACK RECEIVED from product detail for product: $productId');
              debugPrint('🔄 Current wishlist before callback: $_wishlistItems');
              
              // Call sync immediately - this will update the UI right away
              _syncWishlistStateFromProductDetail(productId);
            },
            'isInWishlist': (String productId) {
              return _isInWishlist(productId);
            },
          },
        );
        
        // Refresh wishlist when returning from product detail screen
        if (mounted && result == true) {
          debugPrint('🔄 Refreshing wishlist after returning from product detail');
          await _loadWishlistFromSupabase();
          if (mounted) {
            setState(() {
              _wishlistItems = Set<String>.from(_wishlistItems);
            });
            _wishlistNotifier.value = Set<String>.from(_wishlistItems);
          }
        }
      },
      child: Container(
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
                        Colors.blue.shade200,
                        Colors.blue.shade300,
                      ],
                          )
                        : null,
                    ),
                  child: imageUrl == null || imageUrl.toString().isEmpty
                      ? Center(
                    child: Icon(
                            Icons.inventory_2,
                            size: 30,
                      color: const Color(0xFFFFFFFF),
                    ),
                        )
                      : null,
                  ),
                // Discount badge overlay (top right)
                if (discountPercValue > 0)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${discountPercValue.toStringAsFixed(2)}% OFF',
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                // Stock indicator - Use stock_qty from new schema (fallback to stock for compatibility)
                Builder(
                  builder: (context) {
                    final stockQty = product['stock_qty'] ?? product['stock'] ?? 0;
                    if (stockQty != null && stockQty > 0) {
                      return Positioned(
                        top: 6,
                        left: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.green,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'In Stock',
                            style: GoogleFonts.inter(
                              fontSize: 8,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFFFFFFF),
                            ),
                          ),
                        ),
                      );
                    }
                    return const SizedBox.shrink();
                  },
                ),
              ],
            ),
          ),
          // Product Details
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Price display with discount (compact version)
                        Builder(
                          builder: (context) {
                            final savings = discountPercValue > 0 && originalPrice > priceValue 
                                ? (originalPrice - priceValue) 
                                : 0.0;
                            
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // Original price with strikethrough (if discount exists) - compact
                                if (discountPercValue > 0 && originalPrice > priceValue) ...[
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                                      Text(
                                        formattedOriginalPrice,
                                        style: GoogleFonts.inter(
                                          fontSize: 8,
                                          fontWeight: FontWeight.normal,
                                          color: const Color(0xFFBDBDBD),
                                          decoration: TextDecoration.lineThrough,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Save ₹${_formatNumber(savings)}',
                                        style: GoogleFonts.inter(
                                          fontSize: 8,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.green.shade400,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 1),
                                ],
                                // Discounted price (prominently displayed)
                  Text(
                        'PRICE: $formattedPrice',
                    style: GoogleFonts.inter(
                          fontSize: 10,
                      fontWeight: FontWeight.w600,
                                    color: const Color(0xFFD4AF37), // Gold accent - matching app theme
                    ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                  ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 1),
                        // Product name
                  Text(
                        product['name'] ?? 'Product',
                    style: GoogleFonts.inter(
                            fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFFFFFFFF), // White text
                    ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                  ),
                  Flexible(
                    child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                    children: [
                  Row(
                    children: [
                      Icon(
                            Icons.category,
                            color: const Color(0xFFD4AF37), // Gold accent
                              size: 11,
                          ),
                          const SizedBox(width: 2),
                          Expanded(
                            child: Text(
                              // Show metal_type or category from new schema
                              product['metal_type'] ?? product['category'] ?? 'Jewellery',
                        style: GoogleFonts.inter(
                                  fontSize: 9,
                          color: const Color(0xFFBDBDBD), // Light grey text
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                        const SizedBox(height: 1),
                      // Show purity or gemstone from new schema, fallback to description
                      if (product['purity'] != null || product['gemstone'] != null || product['description'] != null)
                  Text(
                          _getProductDescription(product),
                    style: GoogleFonts.inter(
                              fontSize: 8,
                      color: const Color(0xFFBDBDBD), // Light grey text
                    ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                      // Buy Now button
                      SizedBox(
                        width: double.infinity,
                          height: 26,
                        child: ElevatedButton(
                          onPressed: () async {
                            final result = await Navigator.pushNamed(
                              context,
                              Routes.productDetail,
                              arguments: {
                                'product': product,
                                'onAddToCart': (Map<String, dynamic> product) {
                                  _addToCart(product);
                                },
                                'onToggleWishlist': (String productId) {
                                  // When called from product detail screen, sync the state immediately
                                  // Product detail already saved to Supabase, so we just update local state
                                  debugPrint('🔄 CALLBACK RECEIVED from product detail for product: $productId');
                                  debugPrint('🔄 Current wishlist before callback: $_wishlistItems');
                                  
                                  // Call sync immediately - this will update the UI right away
                                  _syncWishlistStateFromProductDetail(productId);
                                },
                                'isInWishlist': (String productId) {
                                  return _isInWishlist(productId);
                                },
                              },
                            );
                            
                            // Refresh wishlist when returning from product detail screen
                            if (mounted && result == true) {
                              debugPrint('🔄 Refreshing wishlist after returning from product detail');
                              await _loadWishlistFromSupabase();
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFD4AF37), // Gold accent
                            foregroundColor: const Color(0xFFFFFFFF),
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(6),
                            ),
                            elevation: 0,
                          ),
                          child: Text(
                            'View Product',
                            style: GoogleFonts.inter(
                                fontSize: 9,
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
        ],
      ),
      ),
    );
  }

  Widget _buildBottomNavigationBar() {
    return Container(
      decoration: BoxDecoration(
          color: const Color(0xFFFFFFFF),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, -2),
                              ),
                            ],
                          ),
      child: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          if (index == 2) {
            // Navigate to wallet screen
            Navigator.pushNamed(context, Routes.digitalWallet);
          } else if (index == 3) {
            // Navigate to wishlist screen
            // Convert wishlist IDs to full product objects
            debugPrint('=== WISHLIST DEBUG ===');
            debugPrint('Wishlist IDs: $_wishlistItems');
            debugPrint('Total products: ${_merchantProducts.length}');
            
            // Debug all product IDs
            for (var product in _merchantProducts) {
              debugPrint('Product: ${product['name']} (ID: ${product['id']})');
            }
            
            final wishlistProducts = _merchantProducts
                .where((product) => _wishlistItems.contains(product['id']))
                .toList();
            
            debugPrint('Wishlist products found: ${wishlistProducts.length}');
            for (var product in wishlistProducts) {
              debugPrint('Wishlist product: ${product['name']} (ID: ${product['id']})');
            }
            
            // If no products found, check for ID mismatches
            if (wishlistProducts.isEmpty && _wishlistItems.isNotEmpty) {
              debugPrint('WARNING: No wishlist products found but wishlist is not empty!');
              debugPrint('This suggests ID mismatch between wishlist and products');
            }
            debugPrint('=== END WISHLIST DEBUG ===');
            
            Navigator.pushNamed(
              context, 
              Routes.wishlist,
              arguments: {
                'wishlistItems': wishlistProducts,
                'onRemoveFromWishlist': (String productId) {
                  _toggleWishlist(productId);
                },
                'onAddToCart': (Map<String, dynamic> product) {
                  _addToCart(product);
                },
                'onClearWishlist': () {
                  _clearWishlistState();
                },
              },
            );
          } else if (index == 4) {
            // Refresh cart before navigating to cart screen
            context.read<CartProvider>().loadCartItems().then((_) {
              final cartProvider = context.read<CartProvider>();
              Navigator.pushNamed(
                context, 
                Routes.cart,
                arguments: {
                  'cartItems': cartProvider.cartItems.toList(),
                  'onUpdateQuantity': (String productId, int quantity) {
                    _updateCartQuantity(productId, quantity);
                  },
                  'onRemoveFromCart': (String productId) {
                    _removeFromCart(productId);
                  },
                  'onClearCart': () {
                    cartProvider.clearCart();
                  },
                },
              );
            });
          } else {
            final previousIndex = _currentIndex;
            setState(() {
              _currentIndex = index;
            });
            // Refresh loans when switching to Transactions tab
            if (index == 1) {
              // Only reload if we don't have data or if it's a fresh switch from another tab
              if (_userLoanApplications.isEmpty || previousIndex != 1) {
                _loadUserLoanApplications();
              }
            }
            // Refresh cart when switching to Home tab
            if (index == 0) {
              context.read<CartProvider>().loadCartItems();
            }
          }
        },
        type: BottomNavigationBarType.fixed,
        backgroundColor: const Color(0xFF1F1F1F),
        selectedItemColor: Colors.orange,
        unselectedItemColor: Colors.grey.shade600,
        selectedLabelStyle: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: GoogleFonts.inter(
          fontSize: 12,
        ),
        items: [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.description_outlined),
            activeIcon: Icon(Icons.description),
            label: 'Transactions',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.wallet_outlined),
            activeIcon: Icon(Icons.wallet),
            label: 'Wallet',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.favorite_outline),
            activeIcon: Icon(Icons.favorite),
            label: 'Wishlist',
          ),
          BottomNavigationBarItem(
            icon: Consumer<CartProvider>(
              builder: (context, cartProvider, child) {
                return Stack(
                  children: [
                    Icon(Icons.shopping_cart_outlined),
                    if (cartProvider.cartItemCount > 0)
                      Positioned(
                        right: 0,
                        top: 0,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: Colors.red,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 16,
                            minHeight: 16,
                          ),
                          child: Text(
                            '${cartProvider.cartItemCount}',
                            style: GoogleFonts.inter(
                              color: const Color(0xFFFFFFFF),
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            activeIcon: Consumer<CartProvider>(
              builder: (context, cartProvider, child) {
                return Stack(
                  children: [
                    Icon(Icons.shopping_cart),
                    if (cartProvider.cartItemCount > 0)
                      Positioned(
                        right: 0,
                        top: 0,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: Colors.red,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 16,
                            minHeight: 16,
                          ),
                          child: Text(
                            '${cartProvider.cartItemCount}',
                            style: GoogleFonts.inter(
                              color: const Color(0xFFFFFFFF),
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            label: 'Cart',
          ),
        ],
      ),
    );
  }

  void _showLocationOptions() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const LocationSelectionScreen(),
      ),
    );
    
    // Reload default address when returning from location selection
    // This will update the location display if user set a new default address
    _loadDefaultAddress();
  }

  // Helper method to get product description from new schema fields
  String _getProductDescription(Map<String, dynamic> product) {
    // Prefer new schema fields first
    if (product['purity'] != null && product['gemstone'] != null) {
      return '${product['purity']} ${product['gemstone']}';
    } else if (product['purity'] != null) {
      return product['purity'].toString();
    } else if (product['gemstone'] != null) {
      return product['gemstone'].toString();
    } else if (product['metal_type'] != null && product['weight'] != null) {
      return '${product['metal_type']} - ${product['weight']}g';
    } else if (product['description'] != null) {
      return product['description'].toString();
    }
    return '';
  }
}
