import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class FAQsScreen extends StatefulWidget {
  const FAQsScreen({super.key});

  @override
  State<FAQsScreen> createState() => _FAQsScreenState();
}

class _FAQsScreenState extends State<FAQsScreen> {
  final Map<String, List<FAQItem>> _faqCategories = {
    'General': [
      FAQItem(
        question: 'What is SAANVIQ?',
        answer:
            'SAANVIQ is a comprehensive financial platform that offers e-commerce services, loan applications, digital wallet services, and merchant solutions. We provide a one-stop solution for all your financial and shopping needs.',
      ),
      FAQItem(
        question: 'How do I create an account?',
        answer:
            'You can create an account by clicking the "Sign Up" button on the login screen. Fill in your name, email, phone number, and create a secure password. Once registered, you can access all features of the platform.',
      ),
      FAQItem(
        question: 'Is SAANVIQ safe and secure?',
        answer:
            'Yes, SAANVIQ uses industry-standard encryption and security measures to protect your personal and financial information. We comply with all data protection regulations and regularly update our security protocols.',
      ),
      FAQItem(
        question: 'What services does SAANVIQ offer?',
        answer:
            'SAANVIQ offers product purchasing, loan applications, digital wallet services, merchant marketplace, referral loan programs, and comprehensive financial management tools.',
      ),
    ],
    'Account & Profile': [
      FAQItem(
        question: 'How do I update my profile information?',
        answer:
            'Go to your Profile screen and tap on "Edit Profile". You can update your name, email, phone number, address, and other personal information. Changes are saved automatically.',
      ),
      FAQItem(
        question: 'Can I change my password?',
        answer:
            'Yes, you can change your password by going to Account Settings or by using the "Forgot Password" feature on the login screen. You\'ll receive a password reset link via email.',
      ),
      FAQItem(
        question: 'How do I delete my account?',
        answer:
            'To delete your account, please contact our customer support team through the Help section. Account deletion is permanent and all associated data will be removed in accordance with our privacy policy.',
      ),
      FAQItem(
        question: 'What should I do if I forgot my password?',
        answer:
            'Click on "Forgot Password" on the login screen, enter your registered email address, and you\'ll receive instructions to reset your password via email.',
      ),
    ],
    'Orders & Products': [
      FAQItem(
        question: 'How do I place an order?',
        answer:
            'Browse products, add items to your cart, proceed to checkout, select your delivery address, choose a payment method, and confirm your order. You\'ll receive an order confirmation with tracking details.',
      ),
      FAQItem(
        question: 'What payment methods are accepted?',
        answer:
            'We accept credit cards, debit cards, digital wallet payments, UPI, net banking, and cash on delivery (where available). All payment transactions are secure and encrypted.',
      ),
      FAQItem(
        question: 'How can I track my order?',
        answer:
            'Go to "My Orders" in your profile to view all your orders. Click on any order to see detailed tracking information including current status and estimated delivery date.',
      ),
      FAQItem(
        question: 'What is the return and refund policy?',
        answer:
            'Returns are accepted within 7 days of delivery for eligible products. Refunds are processed to the original payment method within 5-7 business days after the return is approved. Some items may be non-returnable.',
      ),
      FAQItem(
        question: 'How do I cancel an order?',
        answer:
            'You can cancel orders from "My Orders" section if the order hasn\'t been shipped yet. Once shipped, you may need to return the product following our return policy.',
      ),
    ],
    'Loans & Finance': [
      FAQItem(
        question: 'How do I apply for a loan?',
        answer:
            'Go to the Loans section, select the loan type you need, fill out the application form with required details, upload necessary documents, and submit. You\'ll receive updates on your application status.',
      ),
      FAQItem(
        question: 'What documents are required for loan applications?',
        answer:
            'Typically required documents include: Aadhaar card, PAN card, bank statements, salary slips (for salaried), income proof (for self-employed), and address proof. Specific requirements vary by loan type.',
      ),
      FAQItem(
        question: 'How long does loan approval take?',
        answer:
            'Loan approval typically takes 2-5 business days after all required documents are submitted. Processing time may vary based on loan amount, type, and verification requirements.',
      ),
      FAQItem(
        question: 'What are the interest rates?',
        answer:
            'Interest rates vary based on loan type, amount, tenure, and your credit profile. Rates are displayed during the application process and are subject to credit assessment.',
      ),
      FAQItem(
        question: 'What is a referral loan?',
        answer:
            'A referral loan allows merchants to refer customers for loans. When a referred customer successfully obtains a loan, the referring merchant may receive benefits or commissions as per the referral program terms.',
      ),
    ],
    'Digital Wallet': [
      FAQItem(
        question: 'What is the SAANVIQ Digital Wallet?',
        answer:
            'The Digital Wallet is a secure payment feature that allows you to store money, make quick payments, receive refunds, and transfer funds. It\'s linked to your account for easy transactions.',
      ),
      FAQItem(
        question: 'How do I add money to my wallet?',
        answer:
            'Go to Digital Wallet section, tap "Add Money", enter the amount, choose a payment method, and confirm. Funds are added instantly to your wallet balance.',
      ),
      FAQItem(
        question: 'Can I withdraw money from my wallet?',
        answer:
            'Yes, you can withdraw money from your wallet to your linked bank account. Go to Digital Wallet, select "Withdraw", enter amount and bank details, and confirm. Withdrawals typically process within 1-2 business days.',
      ),
      FAQItem(
        question: 'Are there any fees for wallet transactions?',
        answer:
            'Adding money to your wallet is free. Some transactions may have minimal fees which are clearly displayed before you complete the transaction. Check the wallet terms for detailed fee structure.',
      ),
    ],
    'Merchant & Selling': [
      FAQItem(
        question: 'How do I become a merchant on SAANVIQ?',
        answer:
            'Go to "Sell on SAANVIQ" in your profile, fill out the merchant registration form, provide business documents, and submit for approval. Our team will review and contact you within 3-5 business days.',
      ),
      FAQItem(
        question: 'What are the merchant fees?',
        answer:
            'Merchant fees vary based on product category and commission structure. Details are provided during merchant registration. Fees are typically charged as a percentage of each sale.',
      ),
      FAQItem(
        question: 'How do I manage my products?',
        answer:
            'As a merchant, you can access the Merchant Dashboard to add, edit, update inventory, manage orders, and track sales. All product management tools are available in the merchant section.',
      ),
      FAQItem(
        question: 'How do I receive payments for sales?',
        answer:
            'Payments are transferred to your registered bank account after order completion and delivery confirmation. Settlement periods and payment schedules are outlined in your merchant agreement.',
      ),
    ],
    'Technical Support': [
      FAQItem(
        question: 'The app is not working properly. What should I do?',
        answer:
            'Try these steps: 1) Close and restart the app, 2) Update to the latest version, 3) Clear app cache, 4) Check your internet connection, 5) If issues persist, contact our support team.',
      ),
      FAQItem(
        question: 'How do I update the app?',
        answer:
            'Update the app through your device\'s app store (Google Play Store for Android, App Store for iOS). Enable automatic updates to always have the latest version with new features and bug fixes.',
      ),
      FAQItem(
        question: 'Can I use the app on multiple devices?',
        answer:
            'Yes, you can log in to your account on multiple devices. However, for security reasons, you may be logged out from other devices when you log in from a new device.',
      ),
      FAQItem(
        question: 'How do I contact customer support?',
        answer:
            'You can contact support through the Help button in the app, email us at support@jewelfinance.com, or call our customer service hotline. Support is available 24/7 for urgent issues.',
      ),
    ],
  };

  final Map<String, bool> _expandedCategories = {};
  final Map<String, Map<int, bool>> _expandedItems = {};

  @override
  void initState() {
    super.initState();
    for (var category in _faqCategories.keys) {
      _expandedCategories[category] = false;
      _expandedItems[category] = {};
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        title: Text(
          'Browse FAQs',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            color: const Color(0xFFFFFFFF),
          ),
        ),
        backgroundColor: const Color(0xFFD4AF37),
        foregroundColor: const Color(0xFFFFFFFF),
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back, color: const Color(0xFFFFFFFF)),
        ),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _faqCategories.length,
        itemBuilder: (context, index) {
          final category = _faqCategories.keys.elementAt(index);
          final items = _faqCategories[category]!;
          final isExpanded = _expandedCategories[category] ?? false;

          return Container(
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: const Color(0xFF1F1F1F),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFF2F2F2F),
                width: 1,
              ),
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
                InkWell(
                  onTap: () {
                    setState(() {
                      _expandedCategories[category] = !isExpanded;
                    });
                  },
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(12),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(
                          _getCategoryIcon(category),
                          color: const Color(0xFFD4AF37),
                          size: 24,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            category,
                            style: GoogleFonts.inter(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFFFFFFF),
                            ),
                          ),
                        ),
                        Icon(
                          isExpanded
                              ? Icons.keyboard_arrow_up
                              : Icons.keyboard_arrow_down,
                          color: const Color(0xFFBDBDBD),
                        ),
                      ],
                    ),
                  ),
                ),
                if (isExpanded)
                  Divider(height: 1, color: const Color(0xFF2F2F2F)),
                if (isExpanded)
                  ...items.asMap().entries.map((entry) {
                    final itemIndex = entry.key;
                    final item = entry.value;
                    final isItemExpanded = _expandedItems[category]![itemIndex] ?? false;

                    return Column(
                      children: [
                        InkWell(
                          onTap: () {
                            setState(() {
                              _expandedItems[category]![itemIndex] = !isItemExpanded;
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(width: 36),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.question,
                                        style: GoogleFonts.inter(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFFFFFFFF),
                                        ),
                                      ),
                                      if (isItemExpanded) ...[
                                        const SizedBox(height: 12),
                                        Text(
                                          item.answer,
                                          style: GoogleFonts.inter(
                                            fontSize: 14,
                                            color: const Color(0xFFBDBDBD),
                                            height: 1.5,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(
                                  isItemExpanded
                                      ? Icons.remove_circle_outline
                                      : Icons.add_circle_outline,
                                  color: const Color(0xFFD4AF37),
                                  size: 20,
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (itemIndex < items.length - 1)
                          Divider(
                            height: 1,
                            indent: 52,
                            color: const Color(0xFF2F2F2F),
                          ),
                      ],
                    );
                  }).toList(),
              ],
            ),
          );
        },
      ),
    );
  }

  IconData _getCategoryIcon(String category) {
    switch (category) {
      case 'General':
        return Icons.info_outline;
      case 'Account & Profile':
        return Icons.person_outline;
      case 'Orders & Products':
        return Icons.shopping_bag_outlined;
      case 'Loans & Finance':
        return Icons.account_balance_outlined;
      case 'Digital Wallet':
        return Icons.account_balance_wallet_outlined;
      case 'Merchant & Selling':
        return Icons.store_outlined;
      case 'Technical Support':
        return Icons.support_agent_outlined;
      default:
        return Icons.help_outline;
    }
  }
}

class FAQItem {
  final String question;
  final String answer;

  FAQItem({required this.question, required this.answer});
}





















