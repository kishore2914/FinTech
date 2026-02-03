import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../../services/location_service.dart';
import '../../data/supabase_service.dart';
import 'location_selection_screen.dart';

class OrderTrackingScreen extends StatefulWidget {
  final Map<String, dynamic> order;

  const OrderTrackingScreen({
    super.key,
    required this.order,
  });

  @override
  State<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends State<OrderTrackingScreen> {
  Map<String, dynamic> get order => widget.order;
  final LocationService _locationService = LocationService();
  final SupabaseService _supabaseService = SupabaseService();
  String? _userName;
  String? _userAddress;
  String? _userPhone;
  bool _isLoadingUserData = true;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    setState(() {
      _isLoadingUserData = true;
    });

    try {
      // Try to get userId from order
      String? userId = order['user_id']?.toString() ?? 
                      order['customer_id']?.toString() ?? 
                      order['applicant_id']?.toString() ??
                      order['userId']?.toString() ?? 
                      order['customerId']?.toString() ?? 
                      order['applicantId']?.toString();

      // If not found in order, try to get from SharedPreferences
      if (userId == null) {
        final prefs = await SharedPreferences.getInstance();
        final userJson = prefs.getString('current_user');
        if (userJson != null) {
          final userData = json.decode(userJson);
          userId = userData['id']?.toString();
        }
      }

      if (userId != null) {
        await _fetchUserData(userId);
      } else {
        // Fallback to order data
        _userName = order['first_name']?.toString() ?? 
                   order['user_name']?.toString() ?? 
                   order['applicant_name']?.toString();
        _userAddress = order['address']?.toString();
        _userPhone = order['mobile_primary']?.toString() ?? 
                    order['phone']?.toString();
      }
    } catch (e) {
      debugPrint('Error loading user data: $e');
      // Fallback to order data
      _userName = order['first_name']?.toString() ?? 
                 order['user_name']?.toString() ?? 
                 order['applicant_name']?.toString();
      _userAddress = order['address']?.toString();
      _userPhone = order['mobile_primary']?.toString() ?? 
                  order['phone']?.toString();
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingUserData = false;
        });
      }
    }
  }

  Future<void> _fetchUserData(String userId) async {
    try {
      // Fetch user data
      final userData = await _supabaseService.getUserById(userId);
      if (userData != null) {
        _userName = userData['full_name']?.toString() ?? 
                   userData['name']?.toString() ?? 
                   userData['first_name']?.toString() ??
                   userData['applicant_name']?.toString();
        _userPhone = userData['mobile_primary']?.toString() ?? 
                    userData['phone']?.toString() ??
                    userData['mobile']?.toString();
        
        // Fallback to order data if Supabase returns null
        if (_userName == null || _userName!.isEmpty) {
          _userName = order['first_name']?.toString() ?? 
                     order['user_name']?.toString() ?? 
                     order['applicant_name']?.toString();
        }
        if (_userPhone == null || _userPhone!.isEmpty) {
          _userPhone = order['mobile_primary']?.toString() ?? 
                      order['phone']?.toString();
        }
      }

      // Fetch user addresses
      final addresses = await _locationService.getUserAddressesByUserId(userId);
      if (addresses.isNotEmpty) {
        // Find default address or use first address
        final defaultAddress = addresses.firstWhere(
          (addr) => addr['is_default'] == true,
          orElse: () => addresses.first,
        );

        final line1 = defaultAddress['line1'] ?? defaultAddress['address_line_1'] ?? '';
        final city = defaultAddress['city'] ?? '';
        final state = defaultAddress['state'] ?? '';
        final pinCode = defaultAddress['pin_code'] ?? defaultAddress['postal_code'] ?? '';
        final country = defaultAddress['country'] ?? '';

        _userAddress = [
          if (line1.isNotEmpty) line1,
          if (city.isNotEmpty) city,
          if (state.isNotEmpty) state,
          if (pinCode.isNotEmpty) pinCode,
          if (country.isNotEmpty && country != 'India') country,
        ].where((e) => e.toString().isNotEmpty).join(', ');

        // Fallback to order data if address is empty
        if (_userAddress == null || _userAddress!.isEmpty) {
          _userAddress = order['address']?.toString();
        }
      } else {
        // Fallback to order data if no addresses found
        _userAddress = order['address']?.toString();
      }
    } catch (e) {
      debugPrint('Error fetching user data: $e');
      // Fallback to order data
      _userName = order['first_name']?.toString() ?? 
                 order['user_name']?.toString() ?? 
                 order['applicant_name']?.toString();
      _userAddress = order['address']?.toString();
      _userPhone = order['mobile_primary']?.toString() ?? 
                  order['phone']?.toString();
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingUserData = false;
        });
      }
    }
  }

  String _formatDate(dynamic date) {
    if (date == null) return 'N/A';
    try {
      final dateStr = date.toString();
      final dateTime = DateTime.parse(dateStr);
      final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      return '${months[dateTime.month - 1]} ${dateTime.day}';
    } catch (e) {
      return date.toString();
    }
  }

  String _formatFullDate(dynamic date) {
    if (date == null) return 'N/A';
    try {
      final dateStr = date.toString();
      final dateTime = DateTime.parse(dateStr);
      final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      return '${months[dateTime.month - 1]} ${dateTime.day}, ${dateTime.year}';
    } catch (e) {
      return date.toString();
    }
  }

  String _getDisplayStatus(Map<String, dynamic> order) {
    final status = (order['order_status'] ?? order['status'] ?? 'processing').toString().toLowerCase();
    if (status == 'shipped' || status == 'on the way') return 'On the way';
    if (status == 'delivered' || status == 'completed') return 'Delivered';
    if (status == 'cancelled' || status == 'cancelled') return 'Cancelled';
    if (status == 'returned' || status == 'refunded') return 'Returned';
    return 'Processing';
  }

  List<Map<String, dynamic>> _getTrackingSteps() {
    final status = _getDisplayStatus(order);
    final orderDate = order['created_at'];
    
    // Generate tracking steps based on order status
    final steps = <Map<String, dynamic>>[];
    
    // Order Confirmed
    steps.add({
      'title': 'Order Confirmed',
      'description': 'Your order has been confirmed',
      'date': orderDate,
      'completed': true,
      'icon': Icons.check_circle,
      'color': Colors.green,
    });
    
    // Processing
    if (status != 'Cancelled') {
      steps.add({
        'title': 'Processing',
        'description': 'Your order is being prepared',
        'date': orderDate != null ? _addDays(orderDate, 1) : null,
        'completed': status != 'Processing',
        'icon': Icons.inventory_2,
        'color': status == 'Processing' ? Colors.orange : Colors.green,
      });
    }
    
    // Shipped / On the way
    if (status == 'On the way' || status == 'Delivered' || status == 'Shipped') {
      steps.add({
        'title': 'Shipped',
        'description': 'Your order has been shipped',
        'date': orderDate != null ? _addDays(orderDate, 2) : null,
        'completed': status == 'Delivered' || status == 'On the way',
        'icon': Icons.local_shipping,
        'color': status == 'Delivered' ? Colors.green : Colors.blue,
      });
    }
    
    // Out for delivery
    if (status == 'Delivered' || status == 'On the way') {
      steps.add({
        'title': 'Out for Delivery',
        'description': 'Your order is out for delivery',
        'date': orderDate != null ? _addDays(orderDate, 3) : null,
        'completed': status == 'Delivered',
        'icon': Icons.delivery_dining,
        'color': status == 'Delivered' ? Colors.green : Colors.orange,
      });
    }
    
    // Delivered
    if (status == 'Delivered') {
      steps.add({
        'title': 'Delivered',
        'description': 'Your order has been delivered',
        'date': orderDate != null ? _addDays(orderDate, 4) : null,
        'completed': true,
        'icon': Icons.check_circle,
        'color': Colors.green,
      });
    }
    
    // Cancelled
    if (status == 'Cancelled') {
      steps.add({
        'title': 'Cancelled',
        'description': 'Your order has been cancelled',
        'date': orderDate,
        'completed': true,
        'icon': Icons.cancel,
        'color': Colors.red,
      });
    }
    
    return steps;
  }

  DateTime? _addDays(dynamic date, int days) {
    try {
      final dateStr = date.toString();
      final dateTime = DateTime.parse(dateStr);
      return dateTime.add(Duration(days: days));
    } catch (e) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final trackingSteps = _getTrackingSteps();
    final orderId = order['order_id'] ?? order['id'] ?? 'N/A';
    final productName = order['product_name'] ?? 'Product';
    
    return Scaffold(
      backgroundColor: const Color(0xFF1F1F1F),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1F1F1F),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFFFFFFFF)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Track Order',
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: const Color(0xFFFFFFFF),
          ),
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Order Info Card
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(16),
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
                  Row(
                    children: [
                      // Product image
                      if (order['product_image_url'] != null && order['product_image_url'].toString().isNotEmpty)
                        Container(
                          width: 60,
                          height: 60,
                          margin: const EdgeInsets.only(right: 12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            color: const Color(0xFF2F2F2F),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.network(
                              order['product_image_url'].toString(),
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return Icon(Icons.shopping_bag, size: 24, color: const Color(0xFFBDBDBD));
                              },
                            ),
                          ),
                        ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              productName,
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFFFFFFFF),
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Order ID: $orderId',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: const Color(0xFFBDBDBD),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            
            // Tracking Timeline
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.all(16),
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
                    'Tracking Details',
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFFFFFFFF),
                    ),
                  ),
                  const SizedBox(height: 20),
                  ...List.generate(trackingSteps.length, (index) {
                    final step = trackingSteps[index];
                    final isLast = index == trackingSteps.length - 1;
                    final isCompleted = step['completed'] as bool;
                    final stepColor = step['color'] as Color;
                    final icon = step['icon'] as IconData;
                    
                    return _buildTrackingStep(
                      title: step['title'] as String,
                      description: step['description'] as String,
                      date: step['date'],
                      isCompleted: isCompleted,
                      color: stepColor,
                      icon: icon,
                      isLast: isLast,
                    );
                  }),
                ],
              ),
            ),
            
            const SizedBox(height: 16),
            
            // Delivery Address
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.all(16),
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.location_on, size: 20, color: const Color(0xFFBDBDBD)),
                          const SizedBox(width: 8),
                          Text(
                            'Delivery Address',
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFFFFFFF),
                            ),
                          ),
                        ],
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          // Navigate to location selection screen to edit address
                          final result = await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const LocationSelectionScreen(),
                            ),
                          );
                          
                          // Reload user data when returning from location selection
                          if (mounted) {
                            await _loadUserData();
                          }
                        },
                        icon: Icon(
                          Icons.edit_outlined,
                          size: 16,
                          color: const Color(0xFFD4AF37),
                        ),
                        label: Text(
                          'Edit',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFD4AF37),
                          ),
                        ),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_isLoadingUserData)
                    Text(
                      'Loading...',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: const Color(0xFFBDBDBD),
                      ),
                    )
                  else
                    Text(
                      _userAddress?.isNotEmpty == true 
                          ? _userAddress! 
                          : (order['address']?.toString() ?? 'Address not available'),
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: const Color(0xFFBDBDBD),
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  if (_isLoadingUserData == false && (_userPhone != null || order['mobile_primary'] != null || order['phone'] != null)) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Contact: ${_userPhone ?? order['mobile_primary'] ?? order['phone'] ?? ''}',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: const Color(0xFFBDBDBD),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildTrackingStep({
    required String title,
    required String description,
    required dynamic date,
    required bool isCompleted,
    required Color color,
    required IconData icon,
    required bool isLast,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Timeline line and icon
        Column(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isCompleted ? color : const Color(0xFF2F2F2F),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: const Color(0xFFFFFFFF),
                size: 20,
              ),
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 60,
                color: isCompleted ? color : const Color(0xFF2F2F2F),
              ),
          ],
        ),
        const SizedBox(width: 16),
        // Step content
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isCompleted ? color : const Color(0xFFBDBDBD),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: const Color(0xFFBDBDBD),
                  ),
                ),
                if (date != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    _formatFullDate(date),
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: const Color(0xFFBDBDBD).withOpacity(0.7),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}











