import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../services/notification_service.dart';
import '../../app_state.dart';
import '../../data/supabase_service.dart';
import '../../providers/cart_provider.dart';
import '../../providers/cart_provider.dart';
import '../../routes.dart';
import 'package:intl/intl.dart';

class PaymentGatewayScreen extends StatefulWidget {
  final Map<String, dynamic>? arguments;
  
  const PaymentGatewayScreen({
    super.key,
    this.arguments,
  });

  @override
  State<PaymentGatewayScreen> createState() => _PaymentGatewayScreenState();
}

class _PaymentGatewayScreenState extends State<PaymentGatewayScreen> {
  String _selectedPaymentMethod = '';
  bool _isProcessing = false;
  final TextEditingController _cardNumberController = TextEditingController();
  final TextEditingController _expiryController = TextEditingController();
  final TextEditingController _cvvController = TextEditingController();
  final TextEditingController _cardNameController = TextEditingController();
  final TextEditingController _upiIdController = TextEditingController();
  final TextEditingController _netBankingController = TextEditingController();
  Map<String, dynamic>? _shippingAddress;
  int _currentStep = 1; // 1: Order Summary, 2: Payment

  double? _interestRate;
  double? _processingFeeRate;
  String? _merchantPlan;

  @override
  void initState() {
    super.initState();
    // Initialize shipping address from arguments
    final args = widget.arguments ?? {};
    if (args['shippingAddress'] != null) {
      _shippingAddress = args['shippingAddress'];
    }
    _merchantPlan = args['merchantPlan'];
    
    // Auto-select payment method if passed
    if (args['initialMethod'] != null) {
      _selectedPaymentMethod = args['initialMethod'];
    }
    
    debugPrint('💳 PaymentGatewayScreen: Merchant Plan = $_merchantPlan, Selected Method = $_selectedPaymentMethod');
  }

  Future<void> _changeAddress() async {
    final result = await Navigator.pushNamed(
      context, 
      Routes.savedAddresses,
      arguments: {'isSelectionMode': true},
    );
    
    if (result != null && result is Map<String, dynamic>) {
      setState(() {
        _shippingAddress = result;
      });
    }
  }

  List<Map<String, dynamic>> get _paymentMethods {
    final methods = [
    {
      'id': 'card',
      'name': 'Credit/Debit Card',
      'icon': Icons.credit_card,
      'color': Colors.blue,
    },
    {
      'id': 'upi',
      'name': 'UPI',
      'icon': Icons.phone_android,
      'color': const Color(0xFFD4AF37),
    },
    {
      'id': 'netbanking',
      'name': 'Net Banking',
      'icon': Icons.account_balance,
      'color': Colors.green,
    },
    {
      'id': 'wallet',
      'name': 'Digital Wallet',
      'icon': Icons.account_balance_wallet,
      'color': Colors.orange,
    },
  ];

  // Logic to show/hide EMI
  // Only show EMI if merchant plan is growth_60 or growth_90
  final isEmiEnabled = _merchantPlan != null && 
                       (_merchantPlan == 'growth_60' || _merchantPlan == 'growth_90');

  if (isEmiEnabled) {
    methods.add({
      'id': 'emi',
      'name': 'EMI',
      'icon': Icons.calendar_month, // Or any appropriate icon
      'color': Colors.purple,
    });
  }
  
  return methods;
  }


  @override
  Widget build(BuildContext context) {
    final args = widget.arguments ?? {};
    final isCartCheckout = args['isCartCheckout'] == true;
    final cartItems = args['cartItems'] as List<Map<String, dynamic>>?;
    
    double totalAmount;
    String productName;
    
    if (isCartCheckout && cartItems != null && cartItems.isNotEmpty) {
      // Calculate total from cart items
      totalAmount = cartItems.fold(0.0, (sum, item) {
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
      productName = '${cartItems.length} item${cartItems.length > 1 ? 's' : ''} in cart';
    } else {
      // Single product purchase
      final product = args['product'] ?? {};
      
      // Use totalAmount from arguments if available (includes quantity calculation)
      // Otherwise calculate from product price
      if (args['totalAmount'] != null) {
        final passedTotalAmount = args['totalAmount'];
        totalAmount = (passedTotalAmount is int) 
            ? passedTotalAmount.toDouble() 
            : (passedTotalAmount is double) 
                ? passedTotalAmount 
                : (passedTotalAmount is num) 
                    ? passedTotalAmount.toDouble() 
                    : 0.0;
        debugPrint('💰 Payment Gateway: Using totalAmount from arguments: ₹$totalAmount');
      } else {
        // Fallback: calculate from product price (for backward compatibility)
        final priceValue = product['price'];
        final quantity = args['quantity'] as int? ?? 1;
        final unitPrice = (priceValue is int) 
            ? priceValue.toDouble() 
            : (priceValue is double) 
                ? priceValue 
                : (priceValue is num) 
                    ? priceValue.toDouble() 
                    : 0.0;
        totalAmount = unitPrice * quantity;
        debugPrint('💰 Payment Gateway: Calculated totalAmount from price (₹$unitPrice) × quantity ($quantity) = ₹$totalAmount');
      }
      
      productName = args['productName'] as String? ?? product['name'] ?? 'Product';
      debugPrint('💰 Payment Gateway: Product: $productName, Quantity: ${args['quantity'] ?? 1}, Total: ₹$totalAmount');
    }
    

    
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1F1F1F),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () {
            if (_currentStep == 2) {
              setState(() {
                _currentStep = 1;
              });
            } else {
              Navigator.pop(context);
            }
          },
        ),
        title: Text(
          _currentStep == 1 ? 'Order Summary' : 'Payment',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStepper(),
            const SizedBox(height: 24),
            if (_currentStep == 1)
              _buildOrderSummary(productName, totalAmount, isCartCheckout, args)
            else ...[
              _buildPaymentMethods(),
              const SizedBox(height: 24),
              _buildPaymentForm(),
              const SizedBox(height: 24),
              _buildPayNowButton(totalAmount),
            ],
            const SizedBox(height: 100), // Space for bottom bar
          ],
        ),
      ),
      bottomNavigationBar: _currentStep == 2 ? _buildBottomBar(totalAmount) : null,
    );
  }

  Widget _buildStepper() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1F1F1F),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          _buildStepItem(1, 'Address', true),
          _buildStepDivider(true),
          _buildStepItem(2, 'Order Summary', _currentStep >= 1),
          _buildStepDivider(_currentStep >= 2),
          _buildStepItem(3, 'Payment', _currentStep >= 2),
        ],
      ),
    );
  }

  Widget _buildStepItem(int step, String label, bool isActive) {
    bool isCompleted = step < 2 || (step == 2 && _currentStep > 1); // Address is always completed once here
    
    return Expanded(
      child: Column(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isActive ? (isCompleted ? Colors.blue : Colors.blue) : Colors.grey.shade800,
              border: Border.all(
                color: isActive ? Colors.blue : Colors.grey.shade600,
              ),
            ),
            child: Center(
              child: isCompleted
                  ? const Icon(Icons.check, size: 16, color: Colors.white)
                  : Text(
                      '$step',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: isActive ? Colors.white : Colors.grey.shade600,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 10,
              fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
              color: isActive ? Colors.white : Colors.grey.shade500,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildStepDivider(bool isActive) {
    return Container(
      width: 40,
      height: 2,
      color: isActive ? Colors.blue : Colors.grey.shade800,
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
    );
  }

  Widget _buildOrderSummary(String productName, double totalAmount, bool isCartCheckout, Map<String, dynamic> args) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1F1F1F),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Order Summary',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          
          // Product Details Card
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Product Image
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: Colors.grey.shade900,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.shade800),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    (args['product'] != null && (args['product']['image_url'] != null || args['product']['image'] != null))
                        ? (args['product']['image_url'] ?? args['product']['image'])
                        : 'https://via.placeholder.com/80',
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return const Icon(Icons.image_not_supported, color: Colors.grey);
                    },
                  ),
                ),
              ),
              const SizedBox(width: 12),
              
              // Product Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      productName,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Qty: ${args['quantity'] ?? 1}',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: Colors.grey.shade400,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Delivery by ${DateFormat('EEE, MMM d').format(DateTime.now().add(const Duration(days: 5)))}',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Colors.green.shade400,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '₹${_formatNumber(totalAmount)}',
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Delivery Charges',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: Colors.grey.shade400,
                ),
              ),
              Text(
                'FREE',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.green.shade400,
                ),
              ),
            ],
          ),
          if (_shippingAddress != null) ...[
            const SizedBox(height: 12),
            Divider(height: 24, color: Colors.grey.shade800),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Shipping To:',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                TextButton(
                  onPressed: _changeAddress,
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(60, 30),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    foregroundColor: const Color(0xFFD4AF37),
                  ),
                  child: Text(
                    'Change',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_shippingAddress!['type']} - ${_shippingAddress!['address']}',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: Colors.grey.shade400,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${_shippingAddress!['city']}, ${_shippingAddress!['state']} - ${_shippingAddress!['pincode']}',
                   style: GoogleFonts.inter(
                    fontSize: 13,
                    color: Colors.grey.shade400,
                  ),
                ),
              ],
            ),
          ],
          Divider(height: 24, color: Colors.grey.shade800),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total Amount',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              Text(
                '₹${_formatNumber(totalAmount)}',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: () {
                setState(() {
                  _currentStep = 2;
                });
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD4AF37),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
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
    );
  }

  Widget _buildPaymentMethods() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Choose Payment Method',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 16),
        ..._paymentMethods.map((method) => Container(
          margin: const EdgeInsets.only(bottom: 12),
          child: InkWell(
            onTap: () {
              setState(() {
                _selectedPaymentMethod = method['id'];
              });
            },
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _selectedPaymentMethod == method['id'] 
                    ? method['color'].withOpacity(0.1)
                    : const Color(0xFF1F1F1F),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _selectedPaymentMethod == method['id'] 
                      ? method['color']
                      : Colors.grey.shade800,
                  width: _selectedPaymentMethod == method['id'] ? 2 : 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: method['color'].withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      method['icon'],
                      color: method['color'],
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      method['name'],
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  if (_selectedPaymentMethod == method['id'])
                    Icon(
                      Icons.check_circle,
                      color: method['color'],
                      size: 24,
                    ),
                ],
              ),
            ),
          ),
        )),
      ],
    );
  }

  Widget _buildPaymentForm() {
    if (_selectedPaymentMethod.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.grey.shade900,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade800),
        ),
        child: Center(
          child: Text(
            'Please select a payment method',
            style: GoogleFonts.inter(
              fontSize: 16,
              color: Colors.grey.shade400,
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1F1F1F),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Payment Details',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          if (_selectedPaymentMethod == 'card') _buildCardForm(),
          if (_selectedPaymentMethod == 'upi') _buildUPIForm(),
          if (_selectedPaymentMethod == 'netbanking') _buildNetBankingForm(),
          if (_selectedPaymentMethod == 'wallet') _buildWalletForm(),
        ],
      ),
    );
  }

  Widget _buildCardForm() {
    return Column(
      children: [
        TextFormField(
          controller: _cardNameController,
          decoration: InputDecoration(
            labelText: 'Cardholder Name',
            labelStyle: const TextStyle(color: Colors.grey),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey.shade800),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFFD4AF37)),
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            prefixIcon: const Icon(Icons.person, color: Colors.grey),
          ),
          style: const TextStyle(color: Colors.white),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _cardNumberController,
          decoration: InputDecoration(
            labelText: 'Card Number',
            labelStyle: const TextStyle(color: Colors.grey),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey.shade800),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFFD4AF37)),
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            prefixIcon: const Icon(Icons.credit_card, color: Colors.grey),
            hintText: '1234 5678 9012 3456',
            hintStyle: TextStyle(color: Colors.grey.shade600),
          ),
          keyboardType: TextInputType.number,
          style: const TextStyle(color: Colors.white),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _expiryController,
                decoration: InputDecoration(
                  labelText: 'Expiry Date',
                  labelStyle: const TextStyle(color: Colors.grey),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: Colors.grey.shade800),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: Color(0xFFD4AF37)),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  hintText: 'MM/YY',
                  hintStyle: TextStyle(color: Colors.grey.shade600),
                ),
                keyboardType: TextInputType.number,
                style: const TextStyle(color: Colors.white),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: TextFormField(
                controller: _cvvController,
                decoration: InputDecoration(
                  labelText: 'CVV',
                  labelStyle: const TextStyle(color: Colors.grey),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: Colors.grey.shade800),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: Color(0xFFD4AF37)),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  hintText: '123',
                  hintStyle: TextStyle(color: Colors.grey.shade600),
                ),
                keyboardType: TextInputType.number,
                obscureText: true,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildUPIForm() {
    final upiApps = [
      {
        'name': 'Google Pay',
        'icon': Icons.account_balance_wallet,
        'color': Colors.blue,
        'package': 'com.google.android.apps.nbu.paisa.user',
      },
      {
        'name': 'PhonePe',
        'icon': Icons.phone_android,
        'color': const Color(0xFFD4AF37),
        'package': 'com.phonepe.app',
      },
      {
        'name': 'Paytm',
        'icon': Icons.payment,
        'color': Colors.blue.shade800,
        'package': 'net.one97.paytm',
      },
      {
        'name': 'Slice',
        'icon': Icons.credit_card,
        'color': Colors.orange,
        'package': 'com.sliceapp',
      },
      {
        'name': 'Amazon Pay',
        'icon': Icons.shopping_cart,
        'color': Colors.orange.shade600,
        'package': 'in.amazon.mShop.android.shopping',
      },
      {
        'name': 'BHIM',
        'icon': Icons.account_balance,
        'color': Colors.green,
        'package': 'in.org.npci.upiapp',
      },
    ];

    return Column(
      children: [
        Text(
          'Choose UPI App',
          style: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 16),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 3,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: upiApps.length,
          itemBuilder: (context, index) {
            final app = upiApps[index];
            return InkWell(
              onTap: () {
                _launchUPIApp(app['package'] as String, app['name'] as String);
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF1F1F1F),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: app['color'] as Color),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: (app['color'] as Color).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        app['icon'] as IconData,
                        color: app['color'] as Color,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        app['name'] as String,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Colors.white,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF1F1F1F),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFE5C158)),
          ),
          child: Row(
            children: [
              Icon(Icons.info, color: const Color(0xFFD4AF37), size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'You will be redirected to your selected UPI app to complete the payment',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: const Color(0xFFE5C158),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNetBankingForm() {
    return Column(
      children: [
        TextFormField(
          controller: _netBankingController,
          decoration: InputDecoration(
            labelText: 'Select Bank',
            labelStyle: const TextStyle(color: Colors.grey),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey.shade800),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFFD4AF37)),
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            prefixIcon: const Icon(Icons.account_balance, color: Colors.grey),
            suffixIcon: const Icon(Icons.arrow_drop_down, color: Colors.grey),
          ),
          readOnly: true,
          style: const TextStyle(color: Colors.white),
          onTap: () {
            _showBankSelectionDialog();
          },
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.green.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.green.shade200),
          ),
          child: Row(
            children: [
              Icon(Icons.security, color: Colors.green.shade600, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Secure net banking with 256-bit SSL encryption',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: Colors.green.shade700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildWalletForm() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.orange.shade200),
      ),
      child: Column(
        children: [
          Icon(Icons.account_balance_wallet, color: Colors.orange.shade600, size: 48),
          const SizedBox(height: 12),
          Text(
            'Digital Wallet',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.orange.shade700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Pay using your digital wallet balance',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: Colors.orange.shade600,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildPayNowButton(double totalAmount) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        onPressed: _selectedPaymentMethod.isNotEmpty && !_isProcessing
            ? () => _processPayment(totalAmount)
            : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: _selectedPaymentMethod.isNotEmpty 
              ? Colors.green.shade600 
              : Colors.grey.shade400,
          foregroundColor: const Color(0xFFFFFFFF),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        child: _isProcessing
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : Text(
                'Pay ₹${_formatNumber(totalAmount)}',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );
  }

  Widget _buildBottomBar(double totalAmount) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1F1F1F),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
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
                  'Total: ₹${_formatNumber(totalAmount)}',
                  style: GoogleFonts.inter(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                Text(
                  'Including all taxes',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: Colors.grey.shade400,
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
              onPressed: _selectedPaymentMethod.isNotEmpty && !_isProcessing
                  ? () => _processPayment(totalAmount)
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: _selectedPaymentMethod.isNotEmpty 
                    ? Colors.green.shade600 
                    : Colors.grey.shade400,
                foregroundColor: const Color(0xFFFFFFFF),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: _isProcessing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : Text(
                      'Pay Now',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  void _showBankSelectionDialog() {
    final banks = [
      'State Bank of India',
      'HDFC Bank',
      'ICICI Bank',
      'Axis Bank',
      'Kotak Mahindra Bank',
      'Punjab National Bank',
      'Bank of Baroda',
      'Canara Bank',
    ];

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
            'Select Bank',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: banks.map((bank) => ListTile(
              title: Text(
                bank,
                style: GoogleFonts.inter(fontSize: 14),
              ),
              onTap: () {
                setState(() {
                  _netBankingController.text = bank;
                });
                Navigator.pop(context);
              },
            )).toList(),
          ),
        );
      },
    );
  }

  void _launchUPIApp(String packageName, String appName) async {
    // Show loading indicator
    setState(() {
      _isProcessing = true;
    });

    // Simulate app launch delay
    await Future.delayed(const Duration(seconds: 1));

    setState(() {
      _isProcessing = false;
    });

    // Show UPI app launch message
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Opening $appName...',
            style: GoogleFonts.inter(fontSize: 14),
          ),
          backgroundColor: const Color(0xFFD4AF37),
          duration: const Duration(seconds: 2),
        ),
      );

      // Simulate successful payment after UPI app interaction
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) {
          _sendPurchaseNotification();
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Payment completed via $appName!',
                style: GoogleFonts.inter(fontSize: 14),
              ),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 3),
            ),
          );

          // Navigate back to home
          Future.delayed(const Duration(seconds: 2), () {
            if (mounted) {
              Navigator.popUntil(context, (route) => route.isFirst);
            }
          });
        }
      });
    }
  }

  void _processPayment(double totalAmount) async {
    setState(() {
      _isProcessing = true;
    });

    // Simulate payment processing
    await Future.delayed(const Duration(seconds: 3));

    setState(() {
      _isProcessing = false;
    });

    // Show success message
    if (mounted) {
      _sendPurchaseNotification();
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Payment of ₹${_formatNumber(totalAmount)} completed successfully!',
            style: GoogleFonts.inter(fontSize: 14),
          ),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 3),
        ),
      );

      // Navigate back to home or order confirmation
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) {
          Navigator.popUntil(context, (route) => route.isFirst);
        }
      });
    }
  }

  Future<void> _sendPurchaseNotification() async {
    try {
      final args = widget.arguments ?? {};
      final isCartCheckout = args['isCartCheckout'] == true;
      final cartItems = args['cartItems'] as List<Map<String, dynamic>>?;
      final supabaseService = SupabaseService();
      
      // Get current user ID
      final appState = Provider.of<AppState>(context, listen: false);
      final userId = appState.currentUser?.id;
      
      if (isCartCheckout && cartItems != null && cartItems.isNotEmpty) {
        // Handle cart checkout - process each item
        final orderId = 'ORD${DateTime.now().millisecondsSinceEpoch}';
        double totalAmount = 0.0;
        
        for (var item in cartItems) {
          var product = item['products'];
          if (product is List && product.isNotEmpty) {
            product = product.first;
          }
          if (product is! Map) {
            product = {};
          }
          final productMap = product as Map<String, dynamic>;
          final productId = productMap['id']?.toString();
          final productName = productMap['name'] ?? 'Product';
          final price = (productMap['price'] as num?)?.toDouble() ?? 0.0;
          final quantity = item['quantity'] as int? ?? 1;
          final itemTotal = price * quantity;
          totalAmount += itemTotal;
          final merchantId = productMap['merchant_id']?.toString();
          final productImageUrl = productMap['image_url'] ?? productMap['image'] ?? '';
          
          // Save order for each item
          if (userId != null && productId != null) {
            await supabaseService.saveOrder(
              userId: userId,
              orderId: '${orderId}_${productId}',
              productName: productName,
              productPrice: price,
              productImageUrl: productImageUrl.toString().isNotEmpty ? productImageUrl.toString() : null,
              quantity: quantity,
              totalAmount: itemTotal,
              paymentStatus: 'completed',
              orderStatus: 'processing',
              productId: productId,
              merchantId: merchantId,
            );
            
            // Decrease stock for each item
            await supabaseService.decreaseProductStock(productId, quantity);
          }
        }
        
        // Send notification to buyer
        await NotificationService.sendProductPurchaseNotification(
          productName: '${cartItems.length} item${cartItems.length > 1 ? 's' : ''}',
          amount: totalAmount,
          orderId: orderId,
        );
        
        // Also send transaction notification
        await NotificationService.sendTransactionNotification(
          transactionType: 'payment',
          amount: totalAmount,
          transactionId: orderId,
          orderId: orderId,
          description: 'Cart checkout - ${cartItems.length} item${cartItems.length > 1 ? 's' : ''}',
        );
        
        debugPrint('✅ Cart checkout completed: ${cartItems.length} items, Total: ₹$totalAmount');
        
        // Clear cart after successful payment
        try {
          await supabaseService.clearCart();
          debugPrint('✅ Cart cleared after successful payment');
          
          // Also update CartProvider if available
          try {
            final cartProvider = Provider.of<CartProvider>(context, listen: false);
            cartProvider.clearCart();
            await cartProvider.loadCartItems();
          } catch (e) {
            debugPrint('⚠️ CartProvider not available or error: $e');
          }
        } catch (e) {
          debugPrint('⚠️ Error clearing cart after payment: $e');
          // Don't throw - payment was successful, cart clearing is secondary
        }
      } else {
        // Single product purchase
        final product = args['product'] ?? {};
        final productName = product['name'] ?? 'Product';
        final amount = (product['price'] as num?)?.toDouble() ?? 0.0;
        final orderId = 'ORD${DateTime.now().millisecondsSinceEpoch}';
        final merchantId = product['merchant_id']?.toString();
        final productId = product['id']?.toString();
        final productImageUrl = product['image_url'] ?? product['image'] ?? '';
        final quantity = args['quantity'] as int? ?? 1;
        
        // Save order to purchase_history table
        if (userId != null) {
          await supabaseService.saveOrder(
            userId: userId,
            orderId: orderId,
            productName: productName,
            productPrice: amount,
            productImageUrl: productImageUrl.toString().isNotEmpty ? productImageUrl.toString() : null,
            quantity: quantity,
            totalAmount: amount * quantity,
            paymentStatus: 'completed',
            orderStatus: 'processing',
            productId: productId,
            merchantId: merchantId,
          );
          
          // Decrease stock quantity after successful purchase
          if (productId != null && productId.isNotEmpty) {
            await supabaseService.decreaseProductStock(productId, quantity);
          }
        }
        
        // Send notification to buyer
        await NotificationService.sendProductPurchaseNotification(
          productName: productName,
          amount: amount * quantity,
          orderId: orderId,
        );
        
        // Also send transaction notification
        await NotificationService.sendTransactionNotification(
          transactionType: 'payment',
          amount: amount * quantity,
          transactionId: orderId,
          orderId: orderId,
          description: 'Payment for $productName',
        );
        
        // Send notification to merchant if merchant_id is available
        if (merchantId != null && merchantId.isNotEmpty) {
          await NotificationService.sendMerchantOrderNotification(
            merchantUserId: merchantId,
            productName: productName,
            amount: amount * quantity,
            orderId: orderId,
            paymentMethod: 'direct_payment',
          );
          debugPrint('✅ Merchant notification sent for order: $orderId');
        } else {
          debugPrint('⚠️ Merchant ID not found, skipping merchant notification');
        }
        
        debugPrint('✅ Purchase notification sent for: $productName');
      }
    } catch (e) {
      debugPrint('❌ Error sending purchase notification: $e');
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
}
