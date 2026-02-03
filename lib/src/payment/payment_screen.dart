import 'package:flutter/material.dart';

class PaymentScreen extends StatelessWidget {
  const PaymentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final product = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Text(
          'Payment Gateway',
          style: TextStyle(color: const Color(0xFFFFFFFF), fontWeight: FontWeight.w600),
        ),
        iconTheme: IconThemeData(color: const Color(0xFFFFFFFF)),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Product Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1A1A),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF2A2A2A)),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      product?['image'] ??
                          'https://images.unsplash.com/photo-1516637090014-cb1ab0d08fc7?w=800',
                      height: 80,
                      width: 80,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product?['name'] ?? 'Product',
                          style: const TextStyle(
                            color: const Color(0xFFFFFFFF),
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          product?['category'] ?? '',
                          style: const TextStyle(
                            color: Color(0xFF888888),
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Builder(
                          builder: (context) {
                            final price = product?['price'] ?? 0;
                            final priceValue = (price is num) ? price.toDouble() : (double.tryParse(price.toString()) ?? 0.0);
                            final discountPerc = product?['discount_perc'] ?? product?['discount_percentage'] ?? 0.0;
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
                                      '₹${priceValue.toStringAsFixed(0)}',
                                      style: TextStyle(
                                        color: Colors.amber.shade700,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    if (discountPercValue > 0 && originalPrice > priceValue) ...[
                                      const SizedBox(width: 8),
                                      Text(
                                        '₹${originalPrice.toStringAsFixed(0)}',
                                        style: const TextStyle(
                                          color: Color(0xFF888888),
                                          fontSize: 14,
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
                                      style: TextStyle(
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
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Payment Details
            const Text(
              'Payment Summary',
              style: TextStyle(
                color: const Color(0xFFFFFFFF),
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1A1A),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF2A2A2A)),
              ),
              child: Builder(
                builder: (context) {
                  final price = product?['price'] ?? 0;
                  final priceValue = (price is num) ? price.toDouble() : (double.tryParse(price.toString()) ?? 0.0);
                  final discountPerc = product?['discount_perc'] ?? product?['discount_percentage'] ?? 0.0;
                  final discountPercValue = (discountPerc is num) ? discountPerc.toDouble() : (double.tryParse(discountPerc.toString()) ?? 0.0);
                  final originalPrice = discountPercValue > 0 
                      ? priceValue / (1 - (discountPercValue / 100))
                      : priceValue;
                  
                  return Column(
                    children: [
                      if (discountPercValue > 0 && originalPrice > priceValue) ...[
                        _buildSummaryRow('Original Price', '₹${originalPrice.toStringAsFixed(0)}'),
                        _buildSummaryRow('Discount (${discountPercValue.toStringAsFixed(0)}%)', 
                            '-₹${(originalPrice - priceValue).toStringAsFixed(0)}', isDiscount: true),
                      ],
                      _buildSummaryRow('Subtotal', '₹${priceValue.toStringAsFixed(0)}'),
                      _buildSummaryRow('Taxes (GST 3%)',
                          '₹${(priceValue * 0.03).toStringAsFixed(0)}'),
                      const Divider(color: Color(0xFF2A2A2A)),
                      _buildSummaryRow(
                        'Total',
                        '₹${(priceValue * 1.03).toStringAsFixed(0)}',
                        isTotal: true,
                      ),
                    ],
                  );
                },
              ),
            ),

            const Spacer(),

            // Proceed Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.amber.shade700,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () {
                  // TODO: Integrate payment gateway API
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Redirecting to Payment Gateway...'),
                    ),
                  );
                },
                child: const Text(
                  'Proceed to Pay',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, {bool isTotal = false, bool isDiscount = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: isTotal ? Colors.white : Colors.white70,
              fontSize: isTotal ? 15 : 13,
              fontWeight: isTotal ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: isDiscount ? Colors.green.shade300 : (isTotal ? Colors.amber.shade700 : Colors.white),
              fontSize: isTotal ? 15 : 13,
              fontWeight: isTotal ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}
