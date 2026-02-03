import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import '../../routes.dart';
import '../../data/supabase_service.dart';

class PrivacyCenterScreen extends StatelessWidget {
  const PrivacyCenterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        title: Text(
          'Privacy Center',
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
            // Quick Actions Card
            _buildQuickActionsCard(context),
            const SizedBox(height: 24),
            // Data Collection & Usage
            _buildSection(
              'Data Collection & Usage',
              _buildDataCollectionContent(),
            ),
            const SizedBox(height: 24),
            // Your Privacy Rights
            _buildSection(
              'Your Privacy Rights',
              _buildPrivacyRightsContent(),
            ),
            const SizedBox(height: 24),
            // Security Measures
            _buildSection(
              'Security Measures',
              _buildSecurityContent(),
            ),
            const SizedBox(height: 24),
            // Data Sharing & Third Parties
            _buildSection(
              'Data Sharing & Third Parties',
              _buildDataSharingContent(),
            ),
            const SizedBox(height: 24),
            // Cookie & Tracking Preferences
            _buildSection(
              'Cookie & Tracking Preferences',
              _buildCookieContent(),
            ),
            const SizedBox(height: 24),
            // Children's Privacy
            _buildSection(
              'Children\'s Privacy',
              _buildChildrenPrivacyContent(),
            ),
            const SizedBox(height: 24),
            // Contact Information
            _buildSection(
              'Contact Us',
              _buildContactContent(),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionsCard(BuildContext context) {
    return Container(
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
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.security,
                color: const Color(0xFFD4AF37),
                size: 28,
              ),
              const SizedBox(width: 12),
              Text(
                'Quick Actions',
                style: GoogleFonts.inter(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFFFFFFFF),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildQuickActionButton(
            context,
            icon: Icons.download_outlined,
            title: 'Download My Data',
            subtitle: 'Get a copy of your personal data',
            onTap: () => _showDownloadDataDialog(context),
          ),
          const SizedBox(height: 12),
          _buildQuickActionButton(
            context,
            icon: Icons.delete_outline,
            title: 'Delete My Account',
            subtitle: 'Permanently delete your account and data',
            onTap: () => _navigateToDeleteAccount(context),
            isDestructive: true,
          ),
          const SizedBox(height: 12),
          _buildQuickActionButton(
            context,
            icon: Icons.lock_outline,
            title: 'Change Password',
            subtitle: 'Update your account password',
            onTap: () => _navigateToChangePassword(context),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionButton(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool isDestructive = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF1F1F1F),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isDestructive ? Colors.red.shade400 : const Color(0xFF2F2F2F),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: isDestructive ? Colors.red.shade400 : const Color(0xFFD4AF37),
              size: 24,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: isDestructive ? Colors.red.shade400 : const Color(0xFFFFFFFF),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: const Color(0xFFBDBDBD),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: const Color(0xFFBDBDBD),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(String title, Widget content) {
    return Container(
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

  Widget _buildDataCollectionContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildParagraph(
          'At SAANVIQ, we collect and use your personal information to provide you with the best possible experience. Here\'s what we collect and why:',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Information We Collect'),
        _buildParagraph(
          '• Personal Information: Name, email address, phone number, date of birth, and identification documents\n'
          '• Financial Information: Bank account details, payment methods, transaction history, and credit information\n'
          '• Product Information: Purchase history, wishlist items, cart contents, and product preferences\n'
          '• Loan Information: Loan applications, EMI plans, repayment history, and credit scores\n'
          '• Device Information: Device type, operating system, IP address, and app usage data\n'
          '• Location Information: Address details for delivery and location-based services',
        ),
        const SizedBox(height: 16),
        _buildSubheading('How We Use Your Information'),
        _buildParagraph(
          '• To process and fulfill your orders and loan applications\n'
          '• To provide customer support and respond to your inquiries\n'
          '• To send you important updates about your account, orders, and loans\n'
          '• To improve our services and develop new features\n'
          '• To detect and prevent fraud, abuse, and security threats\n'
          '• To comply with legal obligations and regulatory requirements\n'
          '• To personalize your experience and show relevant products',
        ),
      ],
    );
  }

  Widget _buildPrivacyRightsContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildParagraph(
          'You have several rights regarding your personal data. We are committed to helping you exercise these rights:',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Right to Access'),
        _buildParagraph(
          'You can request a copy of all personal data we hold about you, including your profile information, transaction history, loan applications, and communication records.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Right to Rectification'),
        _buildParagraph(
          'You can update or correct any inaccurate or incomplete personal information through your profile settings or by contacting our support team.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Right to Erasure'),
        _buildParagraph(
          'You can request deletion of your account and all associated data. This will permanently remove your profile, orders, loan applications, and other personal information from our systems.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Right to Data Portability'),
        _buildParagraph(
          'You can request your data in a structured, commonly used format that allows you to transfer it to another service provider.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Right to Object'),
        _buildParagraph(
          'You can object to certain types of data processing, such as marketing communications. You can manage your notification preferences in the app settings.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Right to Restrict Processing'),
        _buildParagraph(
          'You can request that we limit how we use your personal data in certain circumstances, such as when you contest the accuracy of your data.',
        ),
      ],
    );
  }

  Widget _buildSecurityContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildParagraph(
          'We implement industry-standard security measures to protect your personal information:',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Encryption'),
        _buildParagraph(
          'All sensitive data, including financial information and personal details, is encrypted using advanced encryption standards (AES-256) both in transit and at rest.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Secure Authentication'),
        _buildParagraph(
          'We use secure authentication methods including password hashing with salt, two-factor authentication options, and secure session management.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Access Controls'),
        _buildParagraph(
          'We implement strict access controls and role-based permissions to ensure only authorized personnel can access your data, and only when necessary.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Regular Security Audits'),
        _buildParagraph(
          'We conduct regular security audits, vulnerability assessments, and penetration testing to identify and address potential security issues.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Data Breach Response'),
        _buildParagraph(
          'In the unlikely event of a data breach, we have procedures in place to quickly identify, contain, and remediate the issue, and we will notify affected users and relevant authorities as required by law.',
        ),
      ],
    );
  }

  Widget _buildDataSharingContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildParagraph(
          'We may share your information with trusted third parties only when necessary to provide our services:',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Service Providers'),
        _buildParagraph(
          'We work with trusted service providers who help us operate our platform, including payment processors, delivery services, cloud hosting providers, and customer support services. These providers are contractually obligated to protect your data.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Financial Institutions'),
        _buildParagraph(
          'For loan applications and financial services, we may share relevant information with banks, NBFCs, and credit bureaus as required for loan processing and credit assessment.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Legal Requirements'),
        _buildParagraph(
          'We may disclose your information if required by law, court order, or government regulation, or to protect our rights, property, or safety, or that of our users.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Business Transfers'),
        _buildParagraph(
          'In the event of a merger, acquisition, or sale of assets, your information may be transferred to the new entity, subject to the same privacy protections.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('With Your Consent'),
        _buildParagraph(
          'We will only share your information with third parties for purposes other than those described above with your explicit consent.',
        ),
      ],
    );
  }

  Widget _buildCookieContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildParagraph(
          'We use cookies and similar tracking technologies to enhance your experience:',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Types of Cookies'),
        _buildParagraph(
          '• Essential Cookies: Required for the app to function properly, such as authentication and session management\n'
          '• Analytics Cookies: Help us understand how users interact with our app to improve performance\n'
          '• Preference Cookies: Remember your settings and preferences for a personalized experience',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Managing Cookies'),
        _buildParagraph(
          'You can manage cookie preferences through your device settings. However, disabling certain cookies may affect the functionality of the app.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Third-Party Tracking'),
        _buildParagraph(
          'We may use third-party analytics services that use cookies and tracking technologies. These services help us analyze app usage and improve our services. You can opt out of certain tracking through your device settings.',
        ),
      ],
    );
  }

  Widget _buildChildrenPrivacyContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildParagraph(
          'SAANVIQ is not intended for users under the age of 18. We do not knowingly collect personal information from children.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Age Verification'),
        _buildParagraph(
          'During account registration, we verify that users are at least 18 years old. If we become aware that we have collected information from a user under 18, we will take steps to delete that information promptly.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Parental Rights'),
        _buildParagraph(
          'If you are a parent or guardian and believe your child has provided us with personal information, please contact us immediately. We will investigate and delete any such information if found.',
        ),
      ],
    );
  }

  Widget _buildContactContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildParagraph(
          'If you have questions, concerns, or requests regarding your privacy, please contact us:',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Privacy Team'),
        _buildParagraph(
          'Email: support@saanviq.com\n'
          'Phone: 1800 1234 678\n'
          'Address: 118/68, 5th St, Padmanabha Nagar, Adyar, Chennai, Tamil Nadu 600020',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Response Time'),
        _buildParagraph(
          'We aim to respond to all privacy-related inquiries within 30 days. For urgent matters, please contact our customer support team.',
        ),
        const SizedBox(height: 16),
        _buildSubheading('Data Protection Officer'),
        _buildParagraph(
          'For users in regions requiring a Data Protection Officer (DPO), you can contact our DPO directly at dpo@jewelfinance.com.',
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

  void _showDownloadDataDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
            'Download Your Data',
            style: GoogleFonts.inter(
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text(
            'We will prepare a copy of all your personal data. The data will include:\n\n'
            '• Profile information\n'
            '• Transaction history\n'
            '• Loan applications\n'
            '• Order history\n'
            '• Addresses\n'
            '• Wishlist items\n'
            '• Wallet information',
            style: GoogleFonts.inter(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancel',
                style: GoogleFonts.inter(
                  color: Colors.grey.shade600,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);
                await _downloadUserData(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD4AF37),
                foregroundColor: const Color(0xFFFFFFFF),
              ),
              child: Text(
                'Download Now',
                style: GoogleFonts.inter(),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _downloadUserData(BuildContext context) async {
    // Show loading dialog
    if (!context.mounted) return;
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => WillPopScope(
        onWillPop: () async => false,
        child: const Center(
          child: CircularProgressIndicator(),
        ),
      ),
    );

    try {
      final supabaseService = SupabaseService();
      final userData = await supabaseService.collectAllUserData();

      // Convert to JSON with pretty formatting
      const encoder = JsonEncoder.withIndent('  ');
      final jsonString = encoder.convert(userData);

      // Create filename with timestamp
      final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-').split('.')[0];
      final filename = 'saanviq_data_$timestamp.json';

      if (!context.mounted) return;
      Navigator.pop(context); // Close loading dialog

      // Show success dialog with option to share
      if (!context.mounted) return;
      
      final summary = userData['summary'] as Map<String, dynamic>? ?? {};
      final summaryText = '• Orders: ${summary['total_orders'] ?? 0}\n'
          '• Loan Applications: ${summary['total_loan_applications'] ?? 0}\n'
          '• Wishlist Items: ${summary['total_wishlist_items'] ?? 0}\n'
          '• Addresses: ${summary['total_addresses'] ?? 0}\n'
          '• Wallet Transactions: ${summary['total_wallet_transactions'] ?? 0}';
      
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            'Data Ready',
            style: GoogleFonts.inter(
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Your data has been prepared successfully!',
                style: GoogleFonts.inter(),
              ),
              const SizedBox(height: 12),
              Text(
                'Summary:',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                summaryText,
                style: GoogleFonts.inter(
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'You can share this data file or save it to your device.',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Close',
                style: GoogleFonts.inter(
                  color: Colors.grey.shade600,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);
                try {
                  await Share.share(
                    jsonString,
                    subject: 'My SAANVIQ Data Export',
                  );
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Error sharing data: $e'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD4AF37),
                foregroundColor: const Color(0xFFFFFFFF),
              ),
              child: Text(
                'Share Data',
                style: GoogleFonts.inter(),
              ),
            ),
          ],
        ),
      );
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context); // Close loading dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error downloading data: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  }

  void _navigateToDeleteAccount(BuildContext context) {
    Navigator.pop(context); // Close privacy center
    // Show a message that user should use the Delete Account option in Profile
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Please use the "Delete Account" option in your Profile settings.'),
        duration: const Duration(seconds: 3),
        action: SnackBarAction(
          label: 'Go to Profile',
          textColor: const Color(0xFFFFFFFF),
          onPressed: () {
            Navigator.pushNamed(context, Routes.profile);
          },
        ),
      ),
    );
  }

  void _navigateToChangePassword(BuildContext context) {
    // Pop with result to indicate we want to show change password dialog
    Navigator.pop(context, {'action': 'changePassword'});
  }
}

