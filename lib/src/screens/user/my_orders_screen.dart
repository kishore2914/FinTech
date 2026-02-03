import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../app_state.dart';
import '../../data/supabase_service.dart';
import 'order_details_screen.dart';
import 'order_tracking_screen.dart';

class MyOrdersScreen extends StatefulWidget {
  const MyOrdersScreen({super.key});

  @override
  State<MyOrdersScreen> createState() => _MyOrdersScreenState();
}

class _MyOrdersScreenState extends State<MyOrdersScreen> {
  final SupabaseService _supabaseService = SupabaseService();
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _allOrders = [];
  List<Map<String, dynamic>> _filteredOrders = [];
  bool _isLoading = true;
  
  // Filter states
  Set<String> _selectedStatusFilters = {};
  String? _selectedTimeFilter;
  
  // Available filters
  final List<String> _statusFilters = ['On the way', 'Delivered', 'Cancelled', 'Returned'];
  final List<String> _timeFilters = ['Last 30 days', '2024', '2023', 'Older'];

  @override
  void initState() {
    super.initState();
    _loadOrders();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    _applyFilters();
  }

  Future<void> _loadOrders() async {
    if (!mounted) return;
    
    setState(() {
      _isLoading = true;
    });

    try {
      final appState = Provider.of<AppState>(context, listen: false);
      final userId = appState.currentUser?.id;
      
      if (userId != null) {
        final orders = await _supabaseService.getUserOrders(userId);
        if (mounted) {
          setState(() {
            _allOrders = orders;
            _applyFilters();
          });
        }
      }
    } catch (e) {
      debugPrint('Error loading orders: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _applyFilters() {
    var filtered = List<Map<String, dynamic>>.from(_allOrders);
    
    // Apply search filter
    final searchQuery = _searchController.text.toLowerCase();
    if (searchQuery.isNotEmpty) {
      filtered = filtered.where((order) {
        final productName = (order['product_name'] ?? '').toString().toLowerCase();
        final orderId = (order['order_id'] ?? order['id'] ?? '').toString().toLowerCase();
        return productName.contains(searchQuery) || orderId.contains(searchQuery);
      }).toList();
    }
    
    // Apply status filters
    if (_selectedStatusFilters.isNotEmpty) {
      filtered = filtered.where((order) {
        final status = _getDisplayStatus(order);
        return _selectedStatusFilters.contains(status);
      }).toList();
    }
    
    // Apply time filter
    if (_selectedTimeFilter != null) {
      filtered = filtered.where((order) {
        return _matchesTimeFilter(order, _selectedTimeFilter!);
      }).toList();
    }
    
    setState(() {
      _filteredOrders = filtered;
    });
  }

  String _getDisplayStatus(Map<String, dynamic> order) {
    final status = (order['order_status'] ?? order['status'] ?? 'processing').toString().toLowerCase();
    if (status == 'shipped' || status == 'on the way') return 'On the way';
    if (status == 'delivered' || status == 'completed') return 'Delivered';
    if (status == 'cancelled' || status == 'cancelled') return 'Cancelled';
    if (status == 'returned' || status == 'refunded') return 'Returned';
    return 'On the way'; // Default for processing/placed
  }

  bool _matchesTimeFilter(Map<String, dynamic> order, String filter) {
    try {
      final dateStr = order['created_at']?.toString() ?? '';
      if (dateStr.isEmpty) return false;
      
      final orderDate = DateTime.parse(dateStr);
      final now = DateTime.now();
      
      switch (filter) {
        case 'Last 30 days':
          return orderDate.isAfter(now.subtract(const Duration(days: 30)));
        case '2024':
          return orderDate.year == 2024;
        case '2023':
          return orderDate.year == 2023;
        case 'Older':
          return orderDate.year < 2023;
        default:
          return true;
      }
    } catch (e) {
      return false;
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

  String _formatNumber(dynamic value) {
    if (value == null) return '0';
    final num = double.tryParse(value.toString()) ?? 0;
    return num.toStringAsFixed(0).replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
  }

  void _showFilterBottomSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _FilterBottomSheet(
        selectedStatusFilters: _selectedStatusFilters,
        selectedTimeFilter: _selectedTimeFilter,
        statusFilters: _statusFilters,
        timeFilters: _timeFilters,
        onApply: (statusFilters, timeFilter) {
          setState(() {
            _selectedStatusFilters = statusFilters;
            _selectedTimeFilter = timeFilter;
          });
          _applyFilters();
        },
        onClear: () {
          setState(() {
            _selectedStatusFilters = {};
            _selectedTimeFilter = null;
          });
          _applyFilters();
        },
      ),
    );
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
          'My Orders',
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: const Color(0xFFFFFFFF),
          ),
        ),
      ),
      body: Column(
        children: [
          // Search bar and filters
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: const Color(0xFF1F1F1F),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFF2F2F2F),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF2F2F2F)),
                    ),
                    child: TextField(
                      controller: _searchController,
                      style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFFFFFFFF)),
                      decoration: InputDecoration(
                        hintText: 'Search your order here',
                        hintStyle: GoogleFonts.inter(
                          color: const Color(0xFFBDBDBD),
                          fontSize: 14,
                        ),
                        prefixIcon: const Icon(Icons.search, color: Color(0xFFBDBDBD), size: 20),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                GestureDetector(
                  onTap: _showFilterBottomSheet,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1F1F1F),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF2F2F2F)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.tune, color: Color(0xFFBDBDBD), size: 20),
                        const SizedBox(width: 6),
                        Text(
                          'Filters',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFFBDBDBD),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Orders list
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: Color(0xFFD4AF37)))
                : _filteredOrders.isEmpty
                    ? _buildEmptyState()
                    : RefreshIndicator(
                        onRefresh: _loadOrders,
                        color: const Color(0xFFD4AF37),
                        child: ListView.builder(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: _filteredOrders.length,
                          itemBuilder: (context, index) {
                            final order = _filteredOrders[index];
                            return _buildOrderItem(order);
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.shopping_bag_outlined,
            size: 80,
            color: Color(0xFFBDBDBD),
          ),
          const SizedBox(height: 16),
          Text(
            'No orders found',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: const Color(0xFFFFFFFF),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _searchController.text.isNotEmpty || _selectedStatusFilters.isNotEmpty || _selectedTimeFilter != null
                ? 'Try adjusting your filters'
                : 'You haven\'t placed any orders yet',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: const Color(0xFFBDBDBD),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderItem(Map<String, dynamic> order) {
    final status = _getDisplayStatus(order);
    final isDelivered = status == 'Delivered';
    final isCancelled = status == 'Cancelled';
    final isReturned = status == 'Returned';
    
    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => OrderDetailsScreen(order: order),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF1F1F1F),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF2F2F2F)),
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
                // Product image
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: const Color(0xFF2F2F2F),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: order['product_image_url'] != null && order['product_image_url'].toString().isNotEmpty
                        ? Image.network(
                            order['product_image_url'].toString(),
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return const Icon(Icons.shopping_bag, size: 32, color: Color(0xFFBDBDBD));
                            },
                          )
                        : const Icon(Icons.shopping_bag, size: 32, color: Color(0xFFBDBDBD)),
                  ),
                ),
                const SizedBox(width: 12),
                // Product info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Status and date
                      Text(
                        isCancelled
                            ? 'Cancelled on ${_formatFullDate(order['created_at'])}'
                            : isReturned
                                ? 'Returned on ${_formatFullDate(order['created_at'])}'
                                : isDelivered
                                    ? 'Delivered on ${_formatDate(order['created_at'])}'
                                    : 'On the way',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFFBDBDBD),
                        ),
                      ),
                      const SizedBox(height: 6),
                      // Product name
                      Text(
                        order['product_name'] ?? 'Product',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFFFFFFFF),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      // Track button for orders that are not delivered or cancelled - directly below product name
                      if (!isDelivered && !isCancelled) ...[
                        const SizedBox(height: 8),
                        GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => OrderTrackingScreen(order: order),
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFD4AF37).withOpacity(0.2),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: const Color(0xFFD4AF37)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.local_shipping,
                                  size: 10,
                                  color: Color(0xFFD4AF37),
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  'Track',
                                  style: GoogleFonts.inter(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFFD4AF37),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      // Rating option for delivered items
                      if (isDelivered) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            ...List.generate(5, (index) {
                              return const Icon(
                                Icons.star_outline,
                                size: 14,
                                color: Color(0xFFBDBDBD),
                              );
                            }),
                            const SizedBox(width: 6),
                            Text(
                              'Rate this product now',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: const Color(0xFFBDBDBD),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                // Right arrow
                GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => OrderDetailsScreen(order: order),
                      ),
                    );
                  },
                  child: const Icon(
                    Icons.chevron_right,
                    color: Color(0xFFBDBDBD),
                    size: 20,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// Filter Bottom Sheet Widget
class _FilterBottomSheet extends StatefulWidget {
  final Set<String> selectedStatusFilters;
  final String? selectedTimeFilter;
  final List<String> statusFilters;
  final List<String> timeFilters;
  final Function(Set<String>, String?) onApply;
  final VoidCallback onClear;

  const _FilterBottomSheet({
    required this.selectedStatusFilters,
    required this.selectedTimeFilter,
    required this.statusFilters,
    required this.timeFilters,
    required this.onApply,
    required this.onClear,
  });

  @override
  State<_FilterBottomSheet> createState() => _FilterBottomSheetState();
}

class _FilterBottomSheetState extends State<_FilterBottomSheet> {
  late Set<String> _tempStatusFilters;
  late String? _tempTimeFilter;

  @override
  void initState() {
    super.initState();
    _tempStatusFilters = Set<String>.from(widget.selectedStatusFilters);
    _tempTimeFilter = widget.selectedTimeFilter;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.7,
      decoration: const BoxDecoration(
        color: Color(0xFF1F1F1F),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: const Color(0xFF2F2F2F))),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Filters',
                  style: GoogleFonts.inter(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFFFFFFF),
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    setState(() {
                      _tempStatusFilters = {};
                      _tempTimeFilter = null;
                    });
                    widget.onClear();
                    Navigator.pop(context);
                  },
                  child: Text(
                    'Clear Filter',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: const Color(0xFFBDBDBD),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Filter content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Order Status section
                  Text(
                    'Order Status',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFFFFFFF),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: widget.statusFilters.map((filter) {
                      final isSelected = _tempStatusFilters.contains(filter);
                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            if (isSelected) {
                              _tempStatusFilters.remove(filter);
                            } else {
                              _tempStatusFilters.add(filter);
                            }
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(
                            color: isSelected ? const Color(0xFFD4AF37).withOpacity(0.2) : const Color(0xFF2F2F2F),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isSelected ? const Color(0xFFD4AF37) : const Color(0xFF2F2F2F),
                              width: isSelected ? 1.5 : 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                filter,
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: isSelected ? const Color(0xFFD4AF37) : const Color(0xFFFFFFFF),
                                ),
                              ),
                              if (isSelected) ...[
                                const SizedBox(width: 6),
                                const Icon(
                                  Icons.check,
                                  size: 16,
                                  color: Color(0xFFD4AF37),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 24),
                  // Order Time section
                  Text(
                    'Order Time',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFFFFFFF),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: widget.timeFilters.map((filter) {
                      final isSelected = _tempTimeFilter == filter;
                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            _tempTimeFilter = isSelected ? null : filter;
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(
                            color: isSelected ? const Color(0xFFD4AF37).withOpacity(0.2) : const Color(0xFF2F2F2F),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isSelected ? const Color(0xFFD4AF37) : const Color(0xFF2F2F2F),
                              width: isSelected ? 1.5 : 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                filter,
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: isSelected ? const Color(0xFFD4AF37) : const Color(0xFFFFFFFF),
                                ),
                              ),
                              if (isSelected) ...[
                                const SizedBox(width: 6),
                                const Icon(
                                  Icons.check,
                                  size: 16,
                                  color: Color(0xFFD4AF37),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          // Action buttons
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: const Color(0xFF2F2F2F))),
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: const BorderSide(color: Color(0xFF2F2F2F)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      'Cancel',
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFBDBDBD),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      widget.onApply(_tempStatusFilters, _tempTimeFilter);
                      Navigator.pop(context);
                    },
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      backgroundColor: const Color(0xFFD4AF37),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      'Apply',
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFFFFFFF),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
