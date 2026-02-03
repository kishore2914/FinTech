import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class ShippingDetailsScreen extends StatelessWidget {
  const ShippingDetailsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1F1F1F),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1F1F1F),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Shipping Speeds and Charges',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Introduction paragraph
              Text(
                'Learn about the different delivery speeds and shipping charges for SAANVIQ products. The various delivery speeds and associated charges are based on the items in your cart and your delivery address.',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: const Color(0xFFBDBDBD),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 24),
              
              // Browse Help Topics link
              TextButton(
                onPressed: () {
                  // Navigate to help topics if needed
                },
                child: Text(
                  'Browse All Help Topics',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: const Color(0xFFD4AF37),
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              
              // Prime Promotion Box
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF2A2A2A),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: const Color(0xFFD4AF37).withOpacity(0.3),
                    width: 1,
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      'Enjoy FREE 1-day delivery on 40Lakh+ items and more!',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () {
                          // Navigate to Prime signup or show Prime benefits
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFD4AF37),
                          foregroundColor: const Color(0xFF1F1F1F),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: Text(
                          'Sign up Today',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              
              // Fulfilled by Jewel Finance section
              Text(
                'Fulfilled by SAANVIQ and Prime Eligible Items',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 12),
              
              Text(
                'SAANVIQ offers Guaranteed Morning, Same-Day, One/Two-Day Delivery for certain products. Guaranteed Delivery is available in select cities for Prime eligible items.',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: const Color(0xFFBDBDBD),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 12),
              
              // Bullet points
              _buildBulletPoint('Shipment cannot be expedited.'),
              _buildBulletPoint('Shipping address cannot be modified after placing orders.'),
              _buildBulletPoint('The list below provides multiple delivery options to fulfill customer needs.'),
              
              const SizedBox(height: 12),
              
              Text(
                'These charges apply only on Prime eligible and Fulfilled by SAANVIQ items.',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: const Color(0xFFBDBDBD),
                  fontStyle: FontStyle.italic,
                ),
              ),
              const SizedBox(height: 24),
              
              // Delivery Charges Table
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFF3A3A3A)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  children: [
                    // Table Header
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2A2A2A),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(8),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: Text(
                              'Shipping Speed',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFFD4AF37),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              'Charge Per Item: Prime Members*',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFFD4AF37),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              'Charge Per Item**: Non-Prime Customers***',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFFD4AF37),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Table Rows
                    _buildTableRow('Same-Day Delivery', 'Free', '₹99'),
                    _buildTableRow('One-Day Delivery', 'Free', '₹79'),
                    _buildTableRow('Two-Day Delivery', 'Free', '₹59'),
                    _buildTableRow('Standard Delivery****', 'Free', '₹40'),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              
              // Additional Information
              _buildInfoPoint('**', 'Standard Delivery charges are free for non-Prime members for orders ₹499 or more.'),
              _buildInfoPoint('**', 'We deliver orders placed with Standard Delivery in two or more days after they are shipped. You can check the estimated delivery date before ordering.'),
              _buildInfoPoint('***', 'The applicable delivery charge is levied even for multiple quantities of the same product. The shipping fee per item structure is limited to standard and fast track speeds for Prime and non-Prime customers mentioned in the table above.'),
              _buildInfoPoint('****', 'Limited Time Special Offer: Reduced Shipping Fees for Non-Prime Customers'),
              
              const SizedBox(height: 32),
              
              // Seller Fulfilled Items
              Text(
                'Seller Fulfilled Items that Aren\'t Prime Eligible',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 12),
              
              Text(
                'The seller ships these items directly and determines the shipping speeds and costs. You can check these details before ordering.',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: const Color(0xFFBDBDBD),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              
              Text(
                'Delivery charges (if any) apply to both Prime and non-Prime members. To know more, Contact a Marketplace Seller.',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: const Color(0xFFBDBDBD),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 24),
              
              // Disclaimer
              Text(
                'Disclaimer',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              
              Text(
                'There is no Prime offering for international customers. They are charged shipping fees during product purchases from SAANVIQ. The shipping charges are calculated by weight of the product and is mentioned on the product details page.',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: const Color(0xFFBDBDBD),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 32),
              
              // Feedback section
              Text(
                'Was this information helpful?',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 12),
              
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Thank you for your feedback!'),
                            backgroundColor: Colors.green,
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        side: const BorderSide(color: Color(0xFFD4AF37)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        'Yes',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFD4AF37),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('We\'ll improve this information.'),
                            backgroundColor: Colors.orange,
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        side: const BorderSide(color: Color(0xFFD4AF37)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        'No',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFD4AF37),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBulletPoint(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '• ',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: const Color(0xFFD4AF37),
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.inter(
                fontSize: 14,
                color: const Color(0xFFBDBDBD),
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTableRow(String shippingSpeed, String primeCharge, String nonPrimeCharge) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: const Color(0xFF3A3A3A)),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              shippingSpeed,
              style: GoogleFonts.inter(
                fontSize: 14,
                color: Colors.white,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              primeCharge,
              style: GoogleFonts.inter(
                fontSize: 14,
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              nonPrimeCharge,
              style: GoogleFonts.inter(
                fontSize: 14,
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoPoint(String marker, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$marker ',
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: const Color(0xFFD4AF37),
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.inter(
                fontSize: 14,
                color: const Color(0xFFBDBDBD),
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}





















