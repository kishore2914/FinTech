import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_filex/open_filex.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:convert';
import '../../services/invoice_service.dart';
import '../../services/location_service.dart';
import '../../data/supabase_service.dart';
import '../../routes.dart';
import 'order_tracking_screen.dart';
import 'location_selection_screen.dart';

class OrderDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> order;

  const OrderDetailsScreen({
    super.key,
    required this.order,
  });

  @override
  State<OrderDetailsScreen> createState() => _OrderDetailsScreenState();
}

class _OrderDetailsScreenState extends State<OrderDetailsScreen> {
  Map<String, dynamic> get order => widget.order;
  final LocationService _locationService = LocationService();
  final SupabaseService _supabaseService = SupabaseService();
  String? _userName;
  String? _userAddress;
  bool _isLoadingUserData = true;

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

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    try {
      // Debug: Print all order keys to see what's available
      debugPrint('📋 Order keys: ${order.keys.toList()}');
      debugPrint('📋 Order data: ${order.toString()}');
      
      // Get user_id from order - check multiple possible field names
      final userId = order['user_id']?.toString() ?? 
                     order['customer_id']?.toString() ?? 
                     order['applicant_id']?.toString() ??
                     order['userId']?.toString() ??
                     order['customerId']?.toString() ??
                     order['applicantId']?.toString();
      
      debugPrint('🔍 Extracted userId: $userId');
      debugPrint('   user_id: ${order['user_id']}');
      debugPrint('   customer_id: ${order['customer_id']}');
      debugPrint('   applicant_id: ${order['applicant_id']}');
      
      if (userId == null || userId.isEmpty) {
        debugPrint('⚠️ No user_id found in order');
        // Try to get from current user if order doesn't have it
        try {
          final prefs = await SharedPreferences.getInstance();
          final userJson = prefs.getString('current_user');
          if (userJson != null) {
            final userData = jsonDecode(userJson);
            final currentUserId = userData['id']?.toString();
            if (currentUserId != null && currentUserId.isNotEmpty) {
              debugPrint('✅ Using current user ID: $currentUserId');
              await _fetchUserData(currentUserId);
              return;
            }
          }
        } catch (e) {
          debugPrint('⚠️ Error getting current user: $e');
        }
        setState(() {
          _isLoadingUserData = false;
        });
        return;
      }

      await _fetchUserData(userId);
    } catch (e) {
      debugPrint('❌ Error loading user data: $e');
      if (mounted) {
        setState(() {
          _isLoadingUserData = false;
        });
      }
    }
  }

  Future<void> _fetchUserData(String userId) async {
    try {
      debugPrint('📋 Loading user data for order: userId=$userId');

      // Fetch user name from users table
      try {
        final userData = await _supabaseService.getUserById(userId);
        debugPrint('📋 getUserById response: ${userData?.keys.toList()}');
        if (userData != null) {
          _userName = userData['full_name']?.toString() ?? 
                     userData['name']?.toString() ?? 
                     userData['first_name']?.toString() ??
                     userData['applicant_name']?.toString();
          debugPrint('✅ Loaded user name: $_userName');
          if (_userName == null || _userName!.isEmpty) {
            debugPrint('⚠️ User name is empty, checking order data...');
            _userName = order['first_name']?.toString() ?? 
                       order['user_name']?.toString() ?? 
                       order['applicant_name']?.toString();
            debugPrint('   Using order data name: $_userName');
          }
        } else {
          debugPrint('⚠️ getUserById returned null');
          // Fallback to order data
          _userName = order['first_name']?.toString() ?? 
                     order['user_name']?.toString() ?? 
                     order['applicant_name']?.toString();
        }
      } catch (e) {
        debugPrint('⚠️ Error loading user name: $e');
        // Fallback to order data
        _userName = order['first_name']?.toString() ?? 
                   order['user_name']?.toString() ?? 
                   order['applicant_name']?.toString();
      }

      // Fetch user's default address from addresses table
      try {
        final addresses = await _locationService.getUserAddressesByUserId(userId);
        debugPrint('📋 Found ${addresses.length} addresses for user');
        if (addresses.isNotEmpty) {
          // Find default address or use first address
          final defaultAddress = addresses.firstWhere(
            (addr) => addr['is_default'] == true,
            orElse: () => addresses.first,
          );
          
          debugPrint('📋 Using address: ${defaultAddress.keys.toList()}');
          
          // Build address string
          final line1 = defaultAddress['line1']?.toString() ?? '';
          final city = defaultAddress['city']?.toString() ?? '';
          final state = defaultAddress['state']?.toString() ?? '';
          final pinCode = defaultAddress['pin_code']?.toString() ?? '';
          final country = defaultAddress['country']?.toString() ?? '';
          
          debugPrint('   line1: $line1');
          debugPrint('   city: $city');
          debugPrint('   state: $state');
          debugPrint('   pinCode: $pinCode');
          
          final addressParts = [
            if (line1.isNotEmpty) line1,
            if (city.isNotEmpty) city,
            if (state.isNotEmpty) state,
            if (pinCode.isNotEmpty) pinCode,
            if (country.isNotEmpty && country != 'India') country,
          ];
          
          _userAddress = addressParts.join(', ');
          debugPrint('✅ Loaded user address: $_userAddress');
        } else {
          debugPrint('⚠️ No addresses found for user');
          // Fallback to order data
          _userAddress = order['address']?.toString();
        }
      } catch (e) {
        debugPrint('⚠️ Error loading user address: $e');
        // Fallback to order data
        _userAddress = order['address']?.toString();
      }

      if (mounted) {
        setState(() {
          _isLoadingUserData = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Error in _fetchUserData: $e');
      if (mounted) {
        setState(() {
          _isLoadingUserData = false;
        });
      }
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

  Color _getStatusColor(String status) {
    final lowerStatus = status.toLowerCase();
    if (lowerStatus == 'delivered' || lowerStatus == 'completed') {
      return Colors.green;
    } else if (lowerStatus == 'processing' || lowerStatus == 'placed' || lowerStatus == 'on the way') {
      return Colors.orange;
    } else if (lowerStatus == 'shipped') {
      return Colors.blue;
    } else if (lowerStatus == 'cancelled' || lowerStatus == 'failed') {
      return Colors.red;
    }
    return Colors.grey;
  }

  void _copyToClipboard(BuildContext context, String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Order ID copied to clipboard'),
        duration: const Duration(seconds: 2),
        backgroundColor: Colors.green,
      ),
    );
  }

  Future<void> _downloadInvoice(BuildContext context) async {
    // Show loading indicator
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(),
      ),
    );

    try {
      final totalAmount = (order['total_amount'] ?? order['product_price'] ?? order['loan_amount'] ?? 0.0) as num;
      final orderId = (order['order_id'] ?? order['id'] ?? 'N/A').toString();
      final productName = order['product_name'] ?? 'Product';
      final isFinanceOrder = order['order_type'] == 'finance';
      final customerName = order['first_name'] ?? order['user_name'] ?? null;
      final customerAddress = order['address'] ?? null;
      final customerPhone = order['mobile_primary'] ?? order['phone'] ?? null;
      final paymentMethod = isFinanceOrder ? 'Finance (Product Loan)' : 'Direct Payment';

      final filePath = await InvoiceService.generateAndSaveInvoice(
        order: order,
        orderId: orderId,
        productName: productName,
        totalAmount: totalAmount.toDouble(),
        productImageUrl: order['product_image_url']?.toString(),
        customerName: customerName?.toString(),
        customerAddress: customerAddress?.toString(),
        customerPhone: customerPhone?.toString(),
        paymentMethod: paymentMethod,
        isFinanceOrder: isFinanceOrder,
      );

      // Close loading dialog
      if (mounted) {
        Navigator.pop(context);
      }

      if (filePath != null) {
        // Open the file
        await OpenFilex.open(filePath);

        // Show success message
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Invoice saved successfully!\n${filePath.split('/').last}'),
              duration: const Duration(seconds: 4),
              backgroundColor: Colors.green,
              action: SnackBarAction(
                label: 'Open',
                textColor: const Color(0xFFFFFFFF),
                onPressed: () => OpenFilex.open(filePath),
              ),
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Failed to generate invoice. Please try again.'),
              backgroundColor: Colors.red,
              duration: Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      // Close loading dialog
      if (mounted) {
        Navigator.pop(context);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error generating invoice: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  Future<void> _showFullEMIDetails(BuildContext context) async {
    // Try to fetch loan details from database if loan_id is available
    Map<String, dynamic>? loanData;
    double? productInterestRate;
    
    if (order['loan_id'] != null || order['product_loan_id'] != null) {
      try {
        final loanId = order['loan_id'] ?? order['product_loan_id'];
        debugPrint('🔍 Fetching loan details for ID: $loanId');
        
        // Try product_loans table first (most common for finance orders)
        try {
          final client = Supabase.instance.client;
          final productLoanRes = await client
              .from('product_loans')
              .select('*')
              .eq('id', loanId)
              .maybeSingle();
          
          if (productLoanRes != null) {
            loanData = productLoanRes as Map<String, dynamic>;
            debugPrint('✅ Found loan in product_loans table');
            debugPrint('   Loan Amount: ${loanData['loan_amount']}');
            debugPrint('   Tenure: ${loanData['tenure']}');
            debugPrint('   Product ID: ${loanData['product_id']}');
            
            // Fetch interest rate from product table
            if (loanData['product_id'] != null) {
              try {
                final productRes = await client
                    .from('products')
                    .select('interest_rate')
                    .eq('id', loanData['product_id'])
                    .maybeSingle();
                
                if (productRes != null && productRes['interest_rate'] != null) {
                  productInterestRate = (productRes['interest_rate'] is num)
                      ? productRes['interest_rate'].toDouble()
                      : double.tryParse(productRes['interest_rate'].toString());
                  debugPrint('✅ Fetched interest rate from product: $productInterestRate%');
                }
              } catch (e) {
                debugPrint('⚠️ Error fetching product interest rate: $e');
              }
            }
          }
        } catch (e) {
          debugPrint('⚠️ Error fetching from product_loans: $e');
        }
        
        // If not found, try loans table
        if (loanData == null) {
          try {
            final client = Supabase.instance.client;
            final loanRes = await client
                .from('loans')
                .select('*')
                .eq('id', loanId)
                .maybeSingle();
            
            if (loanRes != null) {
              loanData = loanRes as Map<String, dynamic>;
              debugPrint('✅ Found loan in loans table');
              debugPrint('   Loan Amount: ${loanData['loan_amount']}');
              debugPrint('   Tenure: ${loanData['tenure']}');
              debugPrint('   Interest Rate: ${loanData['interest_rate']}');
            }
          } catch (e) {
            debugPrint('⚠️ Error fetching from loans: $e');
          }
        }
      } catch (e) {
        debugPrint('❌ Error fetching loan details: $e');
      }
    }
    
    // Extract EMI details from loan data or order (prefer loan data)
    final sourceData = loanData ?? order;
    final loanAmount = (sourceData['loan_amount'] ?? sourceData['product_price'] ?? sourceData['total_amount'] ?? 0.0) as num;
    final tenureRaw = sourceData['tenure'] ?? sourceData['tenure_months'] ?? 0;
    final tenure = (tenureRaw is num) ? tenureRaw.toInt() : (int.tryParse(tenureRaw.toString()) ?? 0);
    
    // Get interest rate: prefer product interest rate, then from loan/order data, then from product in order, finally default to 10.0
    double interestRate;
    if (productInterestRate != null) {
      interestRate = productInterestRate;
      debugPrint('✅ Using interest rate from product table: $interestRate%');
    } else if (sourceData['interest_rate'] != null || sourceData['interestRate'] != null) {
      final rate = sourceData['interest_rate'] ?? sourceData['interestRate'];
      interestRate = (rate is num) ? rate.toDouble() : (double.tryParse(rate.toString()) ?? 10.0);
      debugPrint('✅ Using interest rate from loan/order data: $interestRate%');
    } else if (order['product_id'] != null) {
      // Try to fetch from product if product_id is in order
      try {
        final client = Supabase.instance.client;
        final productRes = await client
            .from('products')
            .select('interest_rate')
            .eq('id', order['product_id'])
            .maybeSingle();
        
        if (productRes != null && productRes['interest_rate'] != null) {
          interestRate = (productRes['interest_rate'] is num)
              ? productRes['interest_rate'].toDouble()
              : (double.tryParse(productRes['interest_rate'].toString()) ?? 10.0);
          debugPrint('✅ Fetched interest rate from product (via order): $interestRate%');
        } else {
          interestRate = 10.0;
          debugPrint('⚠️ No interest rate found, using default: $interestRate%');
        }
      } catch (e) {
        debugPrint('⚠️ Error fetching product interest rate from order: $e');
        interestRate = 10.0;
      }
    } else {
      interestRate = 10.0;
      debugPrint('⚠️ No interest rate found, using default: $interestRate%');
    }
    final monthlyEMI = sourceData['monthly_emi'] ?? sourceData['calculated_emi'] ?? sourceData['calculatedEMI'] ?? sourceData['emi_amount'];
    final downpayment = sourceData['downpayment_amount'] ?? sourceData['downpayment'] ?? sourceData['down_payment'] ?? 0.0;
    
    debugPrint('📊 EMI Calculation Data:');
    debugPrint('   Loan Amount: $loanAmount');
    debugPrint('   Tenure: $tenure months');
    debugPrint('   Interest Rate: $interestRate%');
    debugPrint('   Downpayment: $downpayment');
    debugPrint('   Monthly EMI (from DB): $monthlyEMI');
    
    // Calculate EMI if not available
    double emiAmount = 0.0;
    if (monthlyEMI != null && monthlyEMI != 0) {
      emiAmount = (monthlyEMI is num) ? monthlyEMI.toDouble() : (double.tryParse(monthlyEMI.toString()) ?? 0.0);
      debugPrint('✅ Using EMI from database: $emiAmount');
    } else if (loanAmount > 0 && tenure > 0) {
      // Calculate EMI using standard formula: E = P ⋅ r ⋅ ( (1 + r)^n / ((1 + r)^n - 1) )
      final principal = (loanAmount as num).toDouble() - (downpayment as num).toDouble();
      final monthlyRate = (interestRate as num).toDouble() / 12 / 100;
      if (monthlyRate > 0 && tenure > 0) {
        // Calculate (1 + r)^n using iterative multiplication
        final onePlusR = 1 + monthlyRate;
        var power = 1.0;
        for (int i = 0; i < tenure; i++) {
          power *= onePlusR;
        }
        if (power > 1) {
          emiAmount = principal * monthlyRate * (power / (power - 1));
          debugPrint('✅ Calculated EMI: $emiAmount');
        }
      }
    } else {
      debugPrint('⚠️ Cannot calculate EMI: loanAmount=$loanAmount, tenure=$tenure');
    }
    
    // Calculate total amount
    final totalEMIAmount = emiAmount * tenure;
    final principalAmount = (loanAmount as num).toDouble() - (downpayment as num).toDouble();
    final interestAmount = totalEMIAmount - principalAmount;
    
    debugPrint('   Calculated EMI: $emiAmount');
    debugPrint('   Total EMI Amount: $totalEMIAmount');
    debugPrint('   Principal Amount: $principalAmount');
    debugPrint('   Interest Amount: $interestAmount');
    
    // Calculate payment schedule
    final paymentSchedule = <Map<String, dynamic>>[];
    
    // Get loan ID for fetching payment statuses
    final loanId = order['loan_id'] ?? order['product_loan_id'] ?? sourceData['id'];
    
    // Determine the start date for EMI installments
    // Priority: 1. Product delivered date, 2. Order delivery date, 3. Loan disbursement date, 4. Order creation date
    DateTime? loanStartDate;
    
    // First, try to get product delivered date from loan data or order
    final productDeliveredDateStr = sourceData['product_delivered_date'] ?? 
                                    sourceData['delivered_at'] ??
                                    sourceData['product_delivery_date'] ??
                                    order['product_delivered_date'] ??
                                    order['delivered_at'];
    
    if (productDeliveredDateStr != null) {
      final parsedProductDeliveredDate = DateTime.tryParse(productDeliveredDateStr.toString());
      if (parsedProductDeliveredDate != null) {
        loanStartDate = parsedProductDeliveredDate;
        debugPrint('✅ Using product delivered date as EMI start date: $loanStartDate');
      }
    }
    
    // If no product delivered date, check if order is delivered and has a delivery date
    if (loanStartDate == null) {
    final orderStatus = (order['order_status'] ?? order['status'] ?? '').toString().toLowerCase();
    final isDelivered = orderStatus == 'delivered' || orderStatus == 'completed';
    
    if (isDelivered) {
      // Try to get delivery date from various possible fields
      final deliveryDateStr = order['delivery_date'] ?? 
                              order['delivered_at'] ?? 
                              order['delivery_date_time'] ??
                              order['updated_at']; // Use updated_at if status is delivered
      
      if (deliveryDateStr != null) {
        final parsedDeliveryDate = DateTime.tryParse(deliveryDateStr.toString());
        if (parsedDeliveryDate != null) {
          loanStartDate = parsedDeliveryDate;
            debugPrint('✅ Using order delivery date as EMI start date: $loanStartDate');
          }
        }
      }
    }
    
    // If no delivery date, try loan disbursement date
    if (loanStartDate == null) {
      final disbursementDateStr = sourceData['disbursement_date'] ?? 
                                   sourceData['loan_disbursement_date'] ??
                                   sourceData['disbursed_at'];
      if (disbursementDateStr != null) {
        final parsedDisbursementDate = DateTime.tryParse(disbursementDateStr.toString());
        if (parsedDisbursementDate != null) {
          loanStartDate = parsedDisbursementDate;
          debugPrint('✅ Using loan disbursement date as EMI start date: $loanStartDate');
        }
      }
    }
    
    // Fallback to order/loan creation date
    if (loanStartDate == null) {
      final loanStartDateStr = sourceData['created_at'] ?? order['created_at'];
      loanStartDate = loanStartDateStr != null 
          ? DateTime.tryParse(loanStartDateStr.toString()) 
          : DateTime.now();
      debugPrint('⚠️ Using order/loan creation date as EMI start date: $loanStartDate');
    }
    
    // Fetch EMI payment statuses and amounts from database
    // Try both emi_status_audit and emi_statuses tables
    Map<int, String> emiStatuses = {};
    Map<int, Map<String, dynamic>> emiAuditData = {};
    final isProductLoan = order['product_loan_id'] != null || sourceData['product_id'] != null;
    
    debugPrint('🔍 Is Product Loan: $isProductLoan');
    debugPrint('   product_loan_id: ${order['product_loan_id']}');
    debugPrint('   product_id: ${sourceData['product_id']}');
    debugPrint('   loanId: $loanId');
    
    if (loanId != null) {
      try {
        // Always try to fetch from audit table first (has amount and status)
        emiAuditData = await _supabaseService.getProductEmiPaymentAudit(loanId.toString());
        debugPrint('✅ Fetched EMI audit data: $emiAuditData');
        
        // If no audit data found, try product EMI statuses (for product loans) or regular EMI statuses
        if (emiAuditData.isEmpty) {
          if (isProductLoan) {
            // Try product_emi_statuses table first, then fallback to emi_statuses
            emiStatuses = await _supabaseService.getProductEmiStatuses(loanId.toString());
            debugPrint('✅ Fetched product EMI statuses (fallback): $emiStatuses');
          } else {
            emiStatuses = await _supabaseService.getEmiPaymentStatuses(loanId.toString());
            debugPrint('✅ Fetched EMI statuses (fallback): $emiStatuses');
          }
        }
      } catch (e) {
        debugPrint('⚠️ Error fetching EMI data: $e');
        // Try fallback to product EMI statuses or regular EMI statuses
        try {
          if (isProductLoan) {
            emiStatuses = await _supabaseService.getProductEmiStatuses(loanId.toString());
            debugPrint('✅ Fetched product EMI statuses (error fallback): $emiStatuses');
          } else {
            emiStatuses = await _supabaseService.getEmiPaymentStatuses(loanId.toString());
            debugPrint('✅ Fetched EMI statuses (error fallback): $emiStatuses');
          }
        } catch (e2) {
          debugPrint('❌ Error fetching EMI statuses: $e2');
        }
      }
    } else {
      debugPrint('⚠️ No loan ID found for fetching EMI data');
    }
    
    if (tenure > 0 && emiAmount > 0) {
      for (int i = 1; i <= tenure; i++) {
        DateTime dueDate;
        if (loanStartDate != null) {
          // Calculate due date by adding months
          final newMonth = loanStartDate.month + i;
          final newYear = loanStartDate.year + ((newMonth - 1) ~/ 12);
          final finalMonth = ((newMonth - 1) % 12) + 1;
          // Handle day overflow (e.g., Jan 31 + 1 month = Feb 28/29)
          final daysInMonth = DateTime(newYear, finalMonth + 1, 0).day;
          final day = loanStartDate.day > daysInMonth ? daysInMonth : loanStartDate.day;
          dueDate = DateTime(newYear, finalMonth, day);
        } else {
          dueDate = DateTime.now().add(Duration(days: 30 * i));
        }
        
        // Get status and amount from database
        // Note: installment_index in database is 0-based, but we use 1-based for display
        String status = 'Pending';
        double installmentAmount = emiAmount;
        
        // Try audit data first (has both status and amount)
        if (emiAuditData.isNotEmpty) {
          final auditData = emiAuditData[i - 1];
          if (auditData != null) {
            status = auditData['status'] as String? ?? 'Pending';
            final auditAmount = auditData['amount'] as double?;
            if (auditAmount != null && auditAmount > 0) {
              installmentAmount = auditAmount;
            }
            debugPrint('   Installment $i: Using audit data - status=$status, amount=$installmentAmount');
          } else {
            debugPrint('   Installment $i: No audit data for this installment');
          }
        } else if (emiStatuses.isNotEmpty) {
          // Use data from emi_statuses table
          status = emiStatuses[i - 1] ?? 'Pending';
          debugPrint('   Installment $i: Using statuses data - status=$status');
        } else {
          debugPrint('   Installment $i: No data found, using default Pending');
        }
        
        paymentSchedule.add({
          'installment': i,
          'dueDate': dueDate,
          'amount': installmentAmount,
          'status': status,
        });
      }
    } else {
      debugPrint('⚠️ Cannot generate payment schedule: tenure=$tenure, emiAmount=$emiAmount');
    }
    
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        backgroundColor: Colors.transparent,
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.95,
            maxHeight: MediaQuery.of(context).size.height * 0.9,
            minWidth: 300,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFF1F1F1F),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: const Color(0xFF2F2F2F),
              width: 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: const Color(0xFF2F2F2F), width: 1),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.account_balance_wallet_outlined,
                      color: const Color(0xFFD4AF37),
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Full EMI Details',
                        style: GoogleFonts.inter(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFFFFFFFF),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close, color: Color(0xFFBDBDBD), size: 20),
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      padding: EdgeInsets.zero,
                    ),
                  ],
                ),
              ),
              // Content
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // EMI Summary Card
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2F2F2F),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Monthly EMI',
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          color: const Color(0xFFBDBDBD),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          emiAmount > 0 ? '₹${_formatNumber(emiAmount)}' : 'N/A',
                                          style: GoogleFonts.inter(
                                            fontSize: 24,
                                            fontWeight: FontWeight.bold,
                                            color: const Color(0xFFD4AF37),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        'Tenure',
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          color: const Color(0xFFBDBDBD),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        tenure > 0 ? '$tenure months' : 'N/A',
                                        style: GoogleFonts.inter(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFFFFFFFF),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Divider(color: const Color(0xFF1F1F1F), height: 1),
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Loan Amount',
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          color: const Color(0xFFBDBDBD),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          '₹${_formatNumber(loanAmount)}',
                                          style: GoogleFonts.inter(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w500,
                                            color: const Color(0xFFFFFFFF),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        'Interest Rate',
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          color: const Color(0xFFBDBDBD),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${(interestRate as num).toStringAsFixed(1)}% p.a.',
                                        style: GoogleFonts.inter(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                          color: const Color(0xFFFFFFFF),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (downpayment > 0) ...[
                              const SizedBox(height: 12),
                              Divider(color: const Color(0xFF1F1F1F), height: 1),
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Text(
                                      'Downpayment',
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        color: const Color(0xFFBDBDBD),
                                      ),
                                    ),
                                  ),
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerRight,
                                      child: Text(
                                        '₹${_formatNumber(downpayment)}',
                                        style: GoogleFonts.inter(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                          color: const Color(0xFFFFFFFF),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 12),
                            Divider(color: const Color(0xFF1F1F1F), height: 1),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Text(
                                    'Total Interest',
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      color: const Color(0xFFBDBDBD),
                                    ),
                                  ),
                                ),
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerRight,
                                    child: Text(
                                      '₹${_formatNumber(interestAmount)}',
                                      style: GoogleFonts.inter(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: const Color(0xFFFFFFFF),
                                      ),
                                    ),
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
                                    'Total Amount',
                                    style: GoogleFonts.inter(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFFFFFFFF),
                                    ),
                                  ),
                                ),
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerRight,
                                    child: Text(
                                      '₹${_formatNumber(totalEMIAmount + (downpayment as num).toDouble())}',
                                      style: GoogleFonts.inter(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: const Color(0xFFD4AF37),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      // Payment Schedule
                      Text(
                        'Complete Payment Schedule',
                        style: GoogleFonts.inter(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFFFFFFFF),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF2F2F2F),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: paymentSchedule.length,
                          itemBuilder: (context, index) {
                            final installment = paymentSchedule[index];
                            final dueDate = installment['dueDate'] as DateTime;
                            final isPastDue = dueDate.isBefore(DateTime.now());
                            
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(
                                    color: const Color(0xFF1F1F1F),
                                    width: index < paymentSchedule.length - 1 ? 1 : 0,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: isPastDue 
                                          ? Colors.red.shade900.withOpacity(0.3)
                                          : const Color(0xFF1F1F1F),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Center(
                                      child: Text(
                                        '${installment['installment']}',
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: isPastDue 
                                              ? Colors.red.shade400
                                              : const Color(0xFFD4AF37),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Installment ${installment['installment']}',
                                          style: GoogleFonts.inter(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w500,
                                            color: const Color(0xFFFFFFFF),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          _formatFullDate(dueDate),
                                          style: GoogleFonts.inter(
                                            fontSize: 12,
                                            color: const Color(0xFFBDBDBD),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '₹${_formatNumber(installment['amount'])}',
                                        style: GoogleFonts.inter(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFFFFFFFF),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Builder(
                                        builder: (context) {
                                          final status = installment['status'] as String;
                                          final statusLower = status.toLowerCase();
                                          final isSuccess = statusLower == 'paid' || 
                                                          statusLower == 'ecs success' ||
                                                          statusLower == 'ecs_success';
                                          final isError = statusLower == 'ecs bounce' ||
                                                         statusLower == 'ecs_bounce' ||
                                                         statusLower == 'due missed' ||
                                                         statusLower == 'due_missed';
                                          final isPending = statusLower == 'pending';
                                          
                                          Color statusColor;
                                          Color backgroundColor;
                                          
                                          if (isPastDue || isError) {
                                            statusColor = Colors.red.shade400;
                                            backgroundColor = Colors.red.shade900.withOpacity(0.3);
                                          } else if (isSuccess) {
                                            statusColor = Colors.green.shade400;
                                            backgroundColor = Colors.green.shade900.withOpacity(0.3);
                                          } else if (isPending) {
                                            statusColor = Colors.orange.shade400;
                                            backgroundColor = Colors.orange.shade900.withOpacity(0.3);
                                          } else {
                                            statusColor = const Color(0xFFBDBDBD);
                                            backgroundColor = const Color(0xFF1F1F1F);
                                          }
                                          
                                          return Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                              color: backgroundColor,
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                              status,
                                          style: GoogleFonts.inter(
                                            fontSize: 10,
                                                color: statusColor,
                                          ),
                                        ),
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 20),
                      // Info message
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2F2F2F).withOpacity(0.5),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 16,
                              color: const Color(0xFFD4AF37),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Payment status will be updated automatically after each payment is processed.',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: const Color(0xFFBDBDBD),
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
              // Footer
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: const Color(0xFF2F2F2F), width: 1),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFD4AF37),
                        foregroundColor: const Color(0xFFFFFFFF),
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        'Close',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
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
  }

  Future<void> _showEMITrackingDetails(BuildContext dialogContext) async {
    // Store the widget's context for later use
    final widgetContext = this.context;
    
    // Try to fetch loan details from database if loan_id is available
    Map<String, dynamic>? loanData;
    double? productInterestRate;
    
    if (order['loan_id'] != null || order['product_loan_id'] != null) {
      try {
        final loanId = order['loan_id'] ?? order['product_loan_id'];
        debugPrint('🔍 Fetching loan details for ID: $loanId');
        
        // Try product_loans table first (most common for finance orders)
        try {
          final client = Supabase.instance.client;
          final productLoanRes = await client
              .from('product_loans')
              .select('*')
              .eq('id', loanId)
              .maybeSingle();
          
          if (productLoanRes != null) {
            loanData = productLoanRes as Map<String, dynamic>;
            debugPrint('✅ Found loan in product_loans table');
            debugPrint('   Product ID: ${loanData['product_id']}');
            
            // Fetch interest rate from product table
            if (loanData['product_id'] != null) {
              try {
                final productRes = await client
                    .from('products')
                    .select('interest_rate')
                    .eq('id', loanData['product_id'])
                    .maybeSingle();
                
                if (productRes != null && productRes['interest_rate'] != null) {
                  productInterestRate = (productRes['interest_rate'] is num)
                      ? productRes['interest_rate'].toDouble()
                      : double.tryParse(productRes['interest_rate'].toString());
                  debugPrint('✅ Fetched interest rate from product: $productInterestRate%');
                }
              } catch (e) {
                debugPrint('⚠️ Error fetching product interest rate: $e');
              }
            }
          }
        } catch (e) {
          debugPrint('⚠️ Error fetching from product_loans: $e');
        }
        
        // If not found, try loans table
        if (loanData == null) {
          try {
            final client = Supabase.instance.client;
            final loanRes = await client
                .from('loans')
                .select('*')
                .eq('id', loanId)
                .maybeSingle();
            
            if (loanRes != null) {
              loanData = loanRes as Map<String, dynamic>;
              debugPrint('✅ Found loan in loans table');
            }
          } catch (e) {
            debugPrint('⚠️ Error fetching from loans: $e');
          }
        }
      } catch (e) {
        debugPrint('❌ Error fetching loan details: $e');
      }
    }
    
    // Extract EMI details from loan data or order (prefer loan data)
    final sourceData = loanData ?? order;
    final loanAmount = (sourceData['loan_amount'] ?? sourceData['product_price'] ?? sourceData['total_amount'] ?? 0.0) as num;
    final tenureRaw = sourceData['tenure'] ?? sourceData['tenure_months'] ?? 0;
    final tenure = (tenureRaw is num) ? tenureRaw.toInt() : (int.tryParse(tenureRaw.toString()) ?? 0);
    
    // Get interest rate: prefer product interest rate, then from loan/order data, then from product in order, finally default to 10.0
    double interestRate;
    if (productInterestRate != null) {
      interestRate = productInterestRate;
      debugPrint('✅ Using interest rate from product table: $interestRate%');
    } else if (sourceData['interest_rate'] != null || sourceData['interestRate'] != null) {
      final rate = sourceData['interest_rate'] ?? sourceData['interestRate'];
      interestRate = (rate is num) ? rate.toDouble() : (double.tryParse(rate.toString()) ?? 10.0);
      debugPrint('✅ Using interest rate from loan/order data: $interestRate%');
    } else if (order['product_id'] != null) {
      // Try to fetch from product if product_id is in order
      try {
        final client = Supabase.instance.client;
        final productRes = await client
            .from('products')
            .select('interest_rate')
            .eq('id', order['product_id'])
            .maybeSingle();
        
        if (productRes != null && productRes['interest_rate'] != null) {
          interestRate = (productRes['interest_rate'] is num)
              ? productRes['interest_rate'].toDouble()
              : (double.tryParse(productRes['interest_rate'].toString()) ?? 10.0);
          debugPrint('✅ Fetched interest rate from product (via order): $interestRate%');
        } else {
          interestRate = 10.0;
          debugPrint('⚠️ No interest rate found, using default: $interestRate%');
        }
      } catch (e) {
        debugPrint('⚠️ Error fetching product interest rate from order: $e');
        interestRate = 10.0;
      }
    } else {
      interestRate = 10.0;
      debugPrint('⚠️ No interest rate found, using default: $interestRate%');
    }
    final monthlyEMI = sourceData['monthly_emi'] ?? sourceData['calculated_emi'] ?? sourceData['calculatedEMI'] ?? sourceData['emi_amount'];
    final downpayment = sourceData['downpayment_amount'] ?? sourceData['downpayment'] ?? sourceData['down_payment'] ?? 0.0;
    
    debugPrint('📊 EMI Calculation Data (Summary Dialog):');
    debugPrint('   Loan Amount: $loanAmount');
    debugPrint('   Tenure: $tenure months');
    debugPrint('   Interest Rate: $interestRate%');
    debugPrint('   Downpayment: $downpayment');
    debugPrint('   Monthly EMI (from DB): $monthlyEMI');
    
    // Calculate EMI if not available
    double emiAmount = 0.0;
    if (monthlyEMI != null && monthlyEMI != 0) {
      emiAmount = (monthlyEMI is num) ? monthlyEMI.toDouble() : (double.tryParse(monthlyEMI.toString()) ?? 0.0);
      debugPrint('✅ Using EMI from database: $emiAmount');
    } else if (loanAmount > 0 && tenure > 0) {
      // Calculate EMI using standard formula: E = P ⋅ r ⋅ ( (1 + r)^n / ((1 + r)^n - 1) )
      final principal = (loanAmount as num).toDouble() - (downpayment as num).toDouble();
      final monthlyRate = (interestRate as num).toDouble() / 12 / 100;
      if (monthlyRate > 0 && tenure > 0) {
        // Calculate (1 + r)^n using iterative multiplication
        final onePlusR = 1 + monthlyRate;
        var power = 1.0;
        for (int i = 0; i < tenure; i++) {
          power *= onePlusR;
        }
        if (power > 1) {
          emiAmount = principal * monthlyRate * (power / (power - 1));
          debugPrint('✅ Calculated EMI: $emiAmount');
        }
      }
    } else {
      debugPrint('⚠️ Cannot calculate EMI: loanAmount=$loanAmount, tenure=$tenure');
    }
    
    // Calculate total amount
    final totalEMIAmount = emiAmount * tenure;
    final principalAmount = (loanAmount as num).toDouble() - (downpayment as num).toDouble();
    final interestAmount = totalEMIAmount - principalAmount;
    
    debugPrint('   Calculated EMI: $emiAmount');
    debugPrint('   Total EMI Amount: $totalEMIAmount');
    debugPrint('   Principal Amount: $principalAmount');
    debugPrint('   Interest Amount: $interestAmount');
    
    // Calculate payment schedule
    final paymentSchedule = <Map<String, dynamic>>[];
    
    // Get loan ID for fetching payment statuses
    final loanId = order['loan_id'] ?? order['product_loan_id'] ?? sourceData['id'];
    
    // Determine the start date for EMI installments
    // Priority: 1. Product delivered date, 2. Order delivery date, 3. Loan disbursement date, 4. Order creation date
    DateTime? loanStartDate;
    
    // First, try to get product delivered date from loan data or order
    final productDeliveredDateStr = sourceData['product_delivered_date'] ?? 
                                    sourceData['delivered_at'] ??
                                    sourceData['product_delivery_date'] ??
                                    order['product_delivered_date'] ??
                                    order['delivered_at'];
    
    if (productDeliveredDateStr != null) {
      final parsedProductDeliveredDate = DateTime.tryParse(productDeliveredDateStr.toString());
      if (parsedProductDeliveredDate != null) {
        loanStartDate = parsedProductDeliveredDate;
        debugPrint('✅ Using product delivered date as EMI start date: $loanStartDate');
      }
    }
    
    // If no product delivered date, check if order is delivered and has a delivery date
    if (loanStartDate == null) {
    final orderStatus = (order['order_status'] ?? order['status'] ?? '').toString().toLowerCase();
    final isDelivered = orderStatus == 'delivered' || orderStatus == 'completed';
    
    if (isDelivered) {
      // Try to get delivery date from various possible fields
      final deliveryDateStr = order['delivery_date'] ?? 
                              order['delivered_at'] ?? 
                              order['delivery_date_time'] ??
                              order['updated_at']; // Use updated_at if status is delivered
      
      if (deliveryDateStr != null) {
        final parsedDeliveryDate = DateTime.tryParse(deliveryDateStr.toString());
        if (parsedDeliveryDate != null) {
          loanStartDate = parsedDeliveryDate;
            debugPrint('✅ Using order delivery date as EMI start date: $loanStartDate');
          }
        }
      }
    }
    
    // If no delivery date, try loan disbursement date
    if (loanStartDate == null) {
      final disbursementDateStr = sourceData['disbursement_date'] ?? 
                                   sourceData['loan_disbursement_date'] ??
                                   sourceData['disbursed_at'];
      if (disbursementDateStr != null) {
        final parsedDisbursementDate = DateTime.tryParse(disbursementDateStr.toString());
        if (parsedDisbursementDate != null) {
          loanStartDate = parsedDisbursementDate;
          debugPrint('✅ Using loan disbursement date as EMI start date: $loanStartDate');
        }
      }
    }
    
    // Fallback to order/loan creation date
    if (loanStartDate == null) {
      final loanStartDateStr = sourceData['created_at'] ?? order['created_at'];
      loanStartDate = loanStartDateStr != null 
          ? DateTime.tryParse(loanStartDateStr.toString()) 
          : DateTime.now();
      debugPrint('⚠️ Using order/loan creation date as EMI start date: $loanStartDate');
    }
    
    // Fetch EMI payment statuses and amounts from database
    // Try both emi_status_audit and emi_statuses tables
    Map<int, String> emiStatuses = {};
    Map<int, Map<String, dynamic>> emiAuditData = {};
    final isProductLoan = order['product_loan_id'] != null || sourceData['product_id'] != null;
    
    debugPrint('🔍 Is Product Loan (_showEMITrackingDetails): $isProductLoan');
    debugPrint('   product_loan_id: ${order['product_loan_id']}');
    debugPrint('   product_id: ${sourceData['product_id']}');
    debugPrint('   loanId: $loanId');
    
    if (loanId != null) {
      try {
        // Always try to fetch from audit table first (has amount and status)
        emiAuditData = await _supabaseService.getProductEmiPaymentAudit(loanId.toString());
        debugPrint('✅ Fetched EMI audit data (_showEMITrackingDetails): $emiAuditData');
        
        // If no audit data found, try product EMI statuses (for product loans) or regular EMI statuses
        if (emiAuditData.isEmpty) {
          if (isProductLoan) {
            // Try product_emi_statuses table first, then fallback to emi_statuses
            emiStatuses = await _supabaseService.getProductEmiStatuses(loanId.toString());
            debugPrint('✅ Fetched product EMI statuses (fallback): $emiStatuses');
          } else {
            emiStatuses = await _supabaseService.getEmiPaymentStatuses(loanId.toString());
            debugPrint('✅ Fetched EMI statuses (fallback): $emiStatuses');
          }
        }
      } catch (e) {
        debugPrint('⚠️ Error fetching EMI data: $e');
        // Try fallback to product EMI statuses or regular EMI statuses
        try {
          if (isProductLoan) {
            emiStatuses = await _supabaseService.getProductEmiStatuses(loanId.toString());
            debugPrint('✅ Fetched product EMI statuses (error fallback): $emiStatuses');
          } else {
            emiStatuses = await _supabaseService.getEmiPaymentStatuses(loanId.toString());
            debugPrint('✅ Fetched EMI statuses (error fallback): $emiStatuses');
          }
        } catch (e2) {
          debugPrint('❌ Error fetching EMI statuses: $e2');
        }
      }
    } else {
      debugPrint('⚠️ No loan ID found for fetching EMI data');
    }
    
    if (tenure > 0 && emiAmount > 0) {
      for (int i = 1; i <= tenure; i++) {
        DateTime dueDate;
        if (loanStartDate != null) {
          // Calculate due date by adding months
          final newMonth = loanStartDate.month + i;
          final newYear = loanStartDate.year + ((newMonth - 1) ~/ 12);
          final finalMonth = ((newMonth - 1) % 12) + 1;
          // Handle day overflow (e.g., Jan 31 + 1 month = Feb 28/29)
          final daysInMonth = DateTime(newYear, finalMonth + 1, 0).day;
          final day = loanStartDate.day > daysInMonth ? daysInMonth : loanStartDate.day;
          dueDate = DateTime(newYear, finalMonth, day);
        } else {
          dueDate = DateTime.now().add(Duration(days: 30 * i));
        }
        
        // Get status and amount from database
        // Note: installment_index in database is 0-based, but we use 1-based for display
        String status = 'Pending';
        double installmentAmount = emiAmount;
        
        // Try audit data first (has both status and amount)
        if (emiAuditData.isNotEmpty) {
          final auditData = emiAuditData[i - 1];
          if (auditData != null) {
            status = auditData['status'] as String? ?? 'Pending';
            final auditAmount = auditData['amount'] as double?;
            if (auditAmount != null && auditAmount > 0) {
              installmentAmount = auditAmount;
            }
            debugPrint('   Installment $i (_showEMITrackingDetails): Using audit data - status=$status, amount=$installmentAmount');
          } else {
            debugPrint('   Installment $i (_showEMITrackingDetails): No audit data for this installment');
          }
        } else if (emiStatuses.isNotEmpty) {
          // Use data from emi_statuses table
          status = emiStatuses[i - 1] ?? 'Pending';
          debugPrint('   Installment $i (_showEMITrackingDetails): Using statuses data - status=$status');
        } else {
          debugPrint('   Installment $i (_showEMITrackingDetails): No data found, using default Pending');
        }
        
        paymentSchedule.add({
          'installment': i,
          'dueDate': dueDate,
          'amount': installmentAmount,
          'status': status,
        });
      }
    } else {
      debugPrint('⚠️ Cannot generate payment schedule: tenure=$tenure, emiAmount=$emiAmount');
    }
    
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        backgroundColor: Colors.transparent,
          child: Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.9,
              minWidth: 300,
              maxHeight: MediaQuery.of(context).size.height * 0.85,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFF1F1F1F),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFF2F2F2F),
                width: 1,
              ),
            ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: const Color(0xFF2F2F2F), width: 1),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.account_balance_wallet_outlined,
                      color: const Color(0xFFD4AF37),
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'EMI Tracking',
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFFFFFFFF),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close, color: Color(0xFFBDBDBD), size: 18),
                      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),
              // Content
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // EMI Summary Card
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2F2F2F),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Monthly EMI',
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          color: const Color(0xFFBDBDBD),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          emiAmount > 0 ? '₹${_formatNumber(emiAmount)}' : 'N/A',
                                          style: GoogleFonts.inter(
                                            fontSize: 24,
                                            fontWeight: FontWeight.bold,
                                            color: const Color(0xFFD4AF37),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        'Tenure',
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          color: const Color(0xFFBDBDBD),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        tenure > 0 ? '$tenure months' : 'N/A',
                                        style: GoogleFonts.inter(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFFFFFFFF),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Divider(color: const Color(0xFF1F1F1F), height: 1),
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Loan Amount',
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          color: const Color(0xFFBDBDBD),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          '₹${_formatNumber(loanAmount)}',
                                          style: GoogleFonts.inter(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w500,
                                            color: const Color(0xFFFFFFFF),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        'Interest Rate',
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          color: const Color(0xFFBDBDBD),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${(interestRate as num).toStringAsFixed(1)}% p.a.',
                                        style: GoogleFonts.inter(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                          color: const Color(0xFFFFFFFF),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (downpayment > 0) ...[
                              const SizedBox(height: 12),
                              Divider(color: const Color(0xFF1F1F1F), height: 1),
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Text(
                                      'Downpayment',
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        color: const Color(0xFFBDBDBD),
                                      ),
                                    ),
                                  ),
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerRight,
                                      child: Text(
                                        '₹${_formatNumber(downpayment)}',
                                        style: GoogleFonts.inter(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                          color: const Color(0xFFFFFFFF),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 12),
                            Divider(color: const Color(0xFF1F1F1F), height: 1),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Text(
                                    'Total Interest',
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      color: const Color(0xFFBDBDBD),
                                    ),
                                  ),
                                ),
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerRight,
                                    child: Text(
                                      '₹${_formatNumber(interestAmount)}',
                                      style: GoogleFonts.inter(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: const Color(0xFFFFFFFF),
                                      ),
                                    ),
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
                                    'Total Amount',
                                    style: GoogleFonts.inter(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFFFFFFFF),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerRight,
                                    child: Text(
                                      '₹${_formatNumber(totalEMIAmount + (downpayment as num).toDouble())}',
                                      style: GoogleFonts.inter(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: const Color(0xFFD4AF37),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      // Payment Schedule
                      Text(
                        'Payment Schedule',
                        style: GoogleFonts.inter(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFFFFFFFF),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF2F2F2F),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: paymentSchedule.length > 12 ? 12 : paymentSchedule.length,
                          itemBuilder: (context, index) {
                            final installment = paymentSchedule[index];
                            final dueDate = installment['dueDate'] as DateTime;
                            final isPastDue = dueDate.isBefore(DateTime.now());
                            
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(
                                    color: const Color(0xFF1F1F1F),
                                    width: index < paymentSchedule.length - 1 ? 1 : 0,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: isPastDue 
                                          ? Colors.red.shade900.withOpacity(0.3)
                                          : const Color(0xFF1F1F1F),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Center(
                                      child: Text(
                                        '${installment['installment']}',
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: isPastDue 
                                              ? Colors.red.shade400
                                              : const Color(0xFFD4AF37),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Installment ${installment['installment']}',
                                          style: GoogleFonts.inter(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w500,
                                            color: const Color(0xFFFFFFFF),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          _formatFullDate(dueDate),
                                          style: GoogleFonts.inter(
                                            fontSize: 12,
                                            color: const Color(0xFFBDBDBD),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '₹${_formatNumber(installment['amount'])}',
                                        style: GoogleFonts.inter(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFFFFFFFF),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Builder(
                                        builder: (context) {
                                          final status = installment['status'] as String;
                                          final statusLower = status.toLowerCase();
                                          final isSuccess = statusLower == 'paid' || 
                                                          statusLower == 'ecs success' ||
                                                          statusLower == 'ecs_success';
                                          final isError = statusLower == 'ecs bounce' ||
                                                         statusLower == 'ecs_bounce' ||
                                                         statusLower == 'due missed' ||
                                                         statusLower == 'due_missed';
                                          final isPending = statusLower == 'pending';
                                          
                                          Color statusColor;
                                          Color backgroundColor;
                                          
                                          if (isPastDue || isError) {
                                            statusColor = Colors.red.shade400;
                                            backgroundColor = Colors.red.shade900.withOpacity(0.3);
                                          } else if (isSuccess) {
                                            statusColor = Colors.green.shade400;
                                            backgroundColor = Colors.green.shade900.withOpacity(0.3);
                                          } else if (isPending) {
                                            statusColor = Colors.orange.shade400;
                                            backgroundColor = Colors.orange.shade900.withOpacity(0.3);
                                          } else {
                                            statusColor = const Color(0xFFBDBDBD);
                                            backgroundColor = const Color(0xFF1F1F1F);
                                          }
                                          
                                          return Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                              color: backgroundColor,
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                              status,
                                          style: GoogleFonts.inter(
                                            fontSize: 10,
                                                color: statusColor,
                                          ),
                                        ),
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                      if (paymentSchedule.length > 12) ...[
                        const SizedBox(height: 12),
                        Text(
                          '... and ${paymentSchedule.length - 12} more installments',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: const Color(0xFFBDBDBD),
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      // Info message
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2F2F2F).withOpacity(0.5),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 16,
                              color: const Color(0xFFD4AF37),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Payment status will be updated automatically after each payment is processed.',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: const Color(0xFFBDBDBD),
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
              // Footer
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: const Color(0xFF2F2F2F), width: 1),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Flexible(
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(
                          'Close',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFBDBDBD),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: ElevatedButton(
                        onPressed: () async {
                          Navigator.pop(dialogContext); // Close the current dialog
                          // Show full EMI details using widget's context
                          await Future.delayed(const Duration(milliseconds: 100));
                          if (mounted) {
                            await _showFullEMIDetails(widgetContext);
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFD4AF37),
                          foregroundColor: const Color(0xFFFFFFFF),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'View Full Details',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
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
  }

  @override
  Widget build(BuildContext context) {
    final status = _getDisplayStatus(order);
    final statusColor = _getStatusColor(status);
    final isDelivered = status == 'Delivered';
    final totalAmount = (order['total_amount'] ?? order['product_price'] ?? order['loan_amount'] ?? 0.0) as num;
    final orderId = order['order_id'] ?? order['id'] ?? 'N/A';
    final isFinanceOrder = order['order_type'] == 'finance';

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
          'Order Details',
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: const Color(0xFFFFFFFF),
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Product Summary Section
            Container(
              margin: const EdgeInsets.all(16),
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
              child: Row(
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
                        Text(
                          order['product_name'] ?? 'Product',
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFFFFFFFF),
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (order['product_category'] != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            order['product_category'].toString(),
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: const Color(0xFFBDBDBD),
                            ),
                          ),
                        ],
                        if (isFinanceOrder) ...[
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFD4AF37).withOpacity(0.2),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: const Color(0xFFD4AF37)),
                            ),
                            child: Text(
                              'Finance Order',
                              style: GoogleFonts.inter(
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFFD4AF37),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Delivery Status Section (if delivered)
            if (isDelivered)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1F1F1F),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.green.shade300, width: 2),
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
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Delivered, ${_formatDate(order['created_at'])}',
                          style: GoogleFonts.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.green.shade300,
                          ),
                        ),
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.green.shade300,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.check, color: Color(0xFFFFFFFF), size: 24),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Your item has been delivered',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: const Color(0xFFBDBDBD),
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Timeline
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.check_circle, color: Colors.green.shade300, size: 16),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Order Confirmed',
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: const Color(0xFFFFFFFF),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Padding(
                                padding: const EdgeInsets.only(left: 24),
                                child: Text(
                                  _formatDate(order['created_at']),
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    color: const Color(0xFFBDBDBD),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 40,
                          height: 2,
                          color: Colors.green.shade300,
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Text(
                                    'Delivered',
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: const Color(0xFFFFFFFF),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Icon(Icons.check_circle, color: Colors.green.shade300, size: 16),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _formatDate(order['created_at']),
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
              )
            else if (status == 'On the way' || status == 'Processing')
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1F1F1F),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFD4AF37), width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                status,
                                style: GoogleFonts.inter(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFFD4AF37),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Your order is being processed',
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  color: const Color(0xFFBDBDBD),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: const Color(0xFFD4AF37),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.local_shipping, color: Color(0xFFFFFFFF), size: 24),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => OrderTrackingScreen(order: order),
                            ),
                          );
                        },
                        icon: const Icon(Icons.local_shipping, size: 18),
                        label: Text(
                          'Track Order',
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
                    ),
                  ],
                ),
              )
            else if (status == 'Cancelled')
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1F1F1F),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.shade300, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cancelled',
                          style: GoogleFonts.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.red.shade300,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'This order has been cancelled',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            color: const Color(0xFFBDBDBD),
                          ),
                        ),
                      ],
                    ),
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.red.shade300,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.cancel, color: Color(0xFFFFFFFF), size: 24),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 16),

            // Delivery Details Section
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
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
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Delivery details',
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFFFFFFFF),
                        ),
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
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.home_outlined, size: 18, color: Color(0xFFBDBDBD)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Home',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFFFFFFFF),
                              ),
                            ),
                            if (_isLoadingUserData)
                              Text(
                                'Loading...',
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  color: const Color(0xFFBDBDBD),
                                ),
                              )
                            else
                              Text(
                                _userAddress?.isNotEmpty == true 
                                    ? _userAddress! 
                                    : (order['address']?.toString() ?? 'Address not available'),
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  color: const Color(0xFFBDBDBD),
                                ),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.person_outline, size: 18, color: Color(0xFFBDBDBD)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_isLoadingUserData)
                              Text(
                                'Loading...',
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFFFFFFFF),
                                ),
                              )
                            else
                              Text(
                                _userName?.isNotEmpty == true 
                                    ? _userName! 
                                    : (order['first_name'] ?? order['user_name'] ?? order['applicant_name'] ?? 'User'),
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFFFFFFFF),
                                ),
                              ),
                            if (order['mobile_primary'] != null || order['phone'] != null)
                              Text(
                                '${order['mobile_primary'] ?? order['phone'] ?? ''}',
                                style: GoogleFonts.inter(
                                  fontSize: 13,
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

            const SizedBox(height: 16),

            // EMI Tracking Section (only show if order has loan/finance)
            if (isFinanceOrder || order['loan_id'] != null || order['product_loan_id'] != null)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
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
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.account_balance_wallet_outlined,
                              size: 20,
                              color: const Color(0xFFD4AF37),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'EMI Tracking',
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFFFFFFFF),
                              ),
                            ),
                          ],
                        ),
                        TextButton.icon(
                          onPressed: () async => await _showEMITrackingDetails(context),
                          icon: Icon(
                            Icons.arrow_forward_ios,
                            size: 14,
                            color: const Color(0xFFD4AF37),
                          ),
                          label: Text(
                            'View Details',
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
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Track your EMI payments',
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: const Color(0xFFFFFFFF),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'View payment schedule, due dates, and payment history',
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

            if (isFinanceOrder || order['loan_id'] != null || order['product_loan_id'] != null)
              const SizedBox(height: 16),

            // Price Details Section
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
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
                  Text(
                    'Price details',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFFFFFFFF),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Listing price',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: const Color(0xFFBDBDBD),
                        ),
                      ),
                      Text(
                        '₹${_formatNumber(totalAmount)}',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: const Color(0xFFBDBDBD),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Special price',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: const Color(0xFFBDBDBD),
                        ),
                      ),
                      Text(
                        '₹${_formatNumber(totalAmount)}',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFFFFFFF),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Total fees',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              color: const Color(0xFFBDBDBD),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.keyboard_arrow_down, size: 16, color: Color(0xFFBDBDBD)),
                        ],
                      ),
                      Text(
                        '₹0',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: const Color(0xFFBDBDBD),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Divider(color: Color(0xFF2F2F2F)),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total amount',
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFFFFFFFF),
                        ),
                      ),
                      Text(
                        '₹${_formatNumber(totalAmount)}',
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFFD4AF37),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Payment Method
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          'Payment method',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            color: const Color(0xFFBDBDBD),
                          ),
                        ),
                      ),
                      Flexible(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.account_balance_wallet, size: 16, color: Color(0xFFBDBDBD)),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                isFinanceOrder ? 'Finance (Product Loan)' : 'Direct Payment',
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: const Color(0xFFFFFFFF),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Download Invoice Button
                  InkWell(
                    onTap: () => _downloadInvoice(context),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD4AF37),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFD4AF37)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.download, size: 20, color: Color(0xFFFFFFFF)),
                          const SizedBox(width: 8),
                          Text(
                            'Download Invoice',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFFFFFFFF),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Order ID Section
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Order ID',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFFFFFFFF),
                    ),
                  ),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () => _copyToClipboard(context, orderId.toString()),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            orderId.toString(),
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              color: const Color(0xFFBDBDBD),
                            ),
                          ),
                        ),
                        const Icon(Icons.copy, size: 18, color: Color(0xFFBDBDBD)),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

