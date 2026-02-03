import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class TermsPoliciesScreen extends StatelessWidget {
  const TermsPoliciesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        title: Text(
          'Terms, Policies and Licenses',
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
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSection(
              'Terms of Service',
              _buildTermsContent(),
            ),
            const SizedBox(height: 24),
            _buildSection(
              'Privacy Policy',
              _buildPrivacyContent(),
            ),
            const SizedBox(height: 24),
            _buildSection(
              'User Agreement',
              _buildUserAgreementContent(),
            ),
            const SizedBox(height: 24),
            _buildSection(
              'Licenses',
              _buildLicensesContent(),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(String title, Widget content) {
    return Container(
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
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: GoogleFonts.inter(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: const Color(0xFFD4AF37),
              ),
            ),
            const SizedBox(height: 16),
            content,
          ],
        ),
      ),
    );
  }

  Widget _buildTermsContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildParagraph(
          'Welcome to SAANVIQ. By accessing and using our platform, you agree to comply with and be bound by the following terms and conditions.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('1. Acceptance of Terms'),
        _buildParagraph(
          'By creating an account or using our services, you acknowledge that you have read, understood, and agree to be bound by these Terms of Service and all applicable laws and regulations.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('2. Services Provided'),
        _buildParagraph(
          'SAANVIQ provides a comprehensive financial platform offering:\n'
          '• Product purchasing and e-commerce services\n'
          '• Loan application and management services\n'
          '• Digital wallet and payment services\n'
          '• Merchant and seller services\n'
          '• Financial advisory and referral services',
        ),
        const SizedBox(height: 16),
        _buildSubheading('3. User Responsibilities'),
        _buildParagraph(
          'Users are responsible for:\n'
          '• Maintaining the confidentiality of account credentials\n'
          '• Providing accurate and truthful information\n'
          '• Complying with all applicable laws and regulations\n'
          '• Using the platform for lawful purposes only\n'
          '• Reporting any suspicious activities immediately',
        ),
        const SizedBox(height: 16),
        _buildSubheading('4. Prohibited Activities'),
        _buildParagraph(
          'Users are prohibited from:\n'
          '• Engaging in fraudulent activities\n'
          '• Attempting to hack or breach security\n'
          '• Posting false or misleading information\n'
          '• Violating intellectual property rights\n'
          '• Using the platform for illegal purposes',
        ),
        const SizedBox(height: 16),
        _buildSubheading('5. Limitation of Liability'),
        _buildParagraph(
          'SAANVIQ shall not be liable for any indirect, incidental, special, consequential, or punitive damages resulting from your use of or inability to use the platform.',
        ),
      ],
    );
  }

  Widget _buildPrivacyContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildParagraph(
          'At SAANVIQ, we are committed to protecting your privacy and personal information. This Privacy Policy explains how we collect, use, and safeguard your data.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('1. Information We Collect'),
        _buildParagraph(
          'We collect the following types of information:\n'
          '• Personal identification information (name, email, phone)\n'
          '• Financial information for transactions and loans\n'
          '• Location data for delivery services\n'
          '• Device information and usage analytics\n'
          '• Payment and billing information',
        ),
        const SizedBox(height: 16),
        _buildSubheading('2. How We Use Your Information'),
        _buildParagraph(
          'Your information is used to:\n'
          '• Process transactions and loan applications\n'
          '• Provide customer support and services\n'
          '• Send important updates and notifications\n'
          '• Improve our platform and user experience\n'
          '• Comply with legal and regulatory requirements',
        ),
        const SizedBox(height: 16),
        _buildSubheading('3. Data Security'),
        _buildParagraph(
          'We implement industry-standard security measures including:\n'
          '• Encryption of sensitive data\n'
          '• Secure authentication protocols\n'
          '• Regular security audits\n'
          '• Access controls and monitoring\n'
          '• Data backup and recovery systems',
        ),
        const SizedBox(height: 16),
        _buildSubheading('4. Data Sharing'),
        _buildParagraph(
          'We do not sell your personal information. We may share data with:\n'
          '• Trusted service providers and partners\n'
          '• Financial institutions for loan processing\n'
          '• Legal authorities when required by law\n'
          '• With your explicit consent',
        ),
        const SizedBox(height: 16),
        _buildSubheading('5. Your Rights'),
        _buildParagraph(
          'You have the right to:\n'
          '• Access your personal data\n'
          '• Correct inaccurate information\n'
          '• Request data deletion\n'
          '• Opt-out of marketing communications\n'
          '• File complaints regarding data handling',
        ),
      ],
    );
  }

  Widget _buildUserAgreementContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildParagraph(
          'This User Agreement governs your relationship with SAANVIQ and outlines the rights and responsibilities of both parties.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Account Registration'),
        _buildParagraph(
          'Users must provide accurate information during registration. You are responsible for maintaining account security and all activities under your account.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Transactions and Payments'),
        _buildParagraph(
          'All transactions are subject to verification. Payment terms, refund policies, and transaction fees are clearly disclosed before completion.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Loan Applications'),
        _buildParagraph(
          'Loan applications are subject to credit checks and approval. Interest rates, terms, and conditions vary based on creditworthiness and loan type.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Merchant and Seller Terms'),
        _buildParagraph(
          'Merchants must comply with platform policies, provide accurate product information, and maintain high service standards. Commission rates and fees apply as per merchant agreement.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Dispute Resolution'),
        _buildParagraph(
          'Disputes are resolved through our customer support team. For unresolved issues, mediation or arbitration may be used as specified in the agreement.',
        ),
      ],
    );
  }

  Widget _buildLicensesContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildParagraph(
          'SAANVIQ operates under the following licenses and regulatory compliance:',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Financial Services License'),
        _buildParagraph(
          'SAANVIQ is licensed to provide financial services including loan referrals and digital payment solutions in accordance with applicable financial regulations.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('E-commerce License'),
        _buildParagraph(
          'Our platform operates as a licensed e-commerce marketplace, facilitating transactions between buyers and sellers while maintaining regulatory compliance.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Data Protection Compliance'),
        _buildParagraph(
          'We comply with data protection regulations including GDPR, CCPA, and local data privacy laws to ensure your information is handled securely and legally.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Payment Processing'),
        _buildParagraph(
          'Payment processing is handled through licensed payment gateway providers that comply with PCI DSS standards and financial regulations.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Intellectual Property'),
        _buildParagraph(
          'All content, trademarks, and intellectual property on the SAANVIQ platform are protected by copyright and trademark laws. Unauthorized use is prohibited.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Contact Information'),
        _buildParagraph(
          'For questions about licenses, terms, or policies, please contact our legal department through the support section of the app.',
        ),
      ],
    );
  }

  Widget _buildSubheading(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Text(
        text,
        style: GoogleFonts.inter(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: const Color(0xFFFFFFFF),
        ),
      ),
    );
  }

  Widget _buildParagraph(String text) {
    return Text(
      text,
      style: GoogleFonts.inter(
        fontSize: 15,
        color: const Color(0xFFBDBDBD),
        height: 1.6,
      ),
    );
  }
}





















