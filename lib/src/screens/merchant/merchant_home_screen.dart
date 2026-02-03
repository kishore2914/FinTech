import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:provider/provider.dart';
import '../../data/supabase_service.dart';
import '../../app_state.dart';
import '../../routes.dart';
import 'merchant_products_screen.dart';
import 'loan_application_dialog.dart';

class MerchantHomeScreen extends StatefulWidget {
  const MerchantHomeScreen({super.key});

  @override
  State<MerchantHomeScreen> createState() => _MerchantHomeScreenState();
}

class _MerchantHomeScreenState extends State<MerchantHomeScreen> with TickerProviderStateMixin {
  late TabController _tabController;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  // Data from Supabase
  List<Map<String, dynamic>> _loans = [];
  List<Map<String, dynamic>> _referrals = [];
  bool _isLoading = true;
  final SupabaseService _supabaseService = SupabaseService();
  
  // Merchant details state - matching your actual merchants table
  Map<String, dynamic> _merchantDetails = {
    'business_nam': '',           // Shop Name
    'business_type': '',          // Business Type
    'business_addr': '',          // Business Address
    'gst_number': '',            // GST Number
    'business_pan': '',          // PAN Number
    'bank_name': '',             // Bank Name
    'account_numl': '',          // Account Number
    'ifsc_code': '',             // IFSC Code
    'website_url': '',           // Website URL
    'email': '',                // Email
    'name': '',                 // Name
  };

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text;
      });
    });
    _loadData();
  }

  Future<void> _loadData() async {
    await _loadMerchantDetails();
    setState(() {
      _isLoading = true;
    });

    try {
      final currentUser = context.read<AppState>().currentUser;
      if (currentUser != null) {
        // Load loans and referrals from Supabase
        final loans = await _supabaseService.fetchLoansByMerchant(currentUser.id);
        final referrals = await _supabaseService.getLoanReferrals(currentUser.id);
        
        setState(() {
          _loans = loans;
          _referrals = referrals;
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading data: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F1724),
      body: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.fromLTRB(20, 50, 20, 20),
            decoration: const BoxDecoration(
              color: Color(0xFF0B1220),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Merchant Dashboard',
                            style: TextStyle(
                              color: const Color(0xFFFFFFFF),
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Manage your merchant operations',
                            style: TextStyle(
                              color: Color(0xFFFFFFFF).withOpacity(0.7),
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                // Tabs
                TabBar(
                  controller: _tabController,
                  indicatorColor: Colors.cyanAccent,
                  labelColor: Colors.cyanAccent,
                  unselectedLabelColor: Color(0xFFFFFFFF).withOpacity(0.7),
                  tabs: const [
                    Tab(text: 'Loans'),
                    Tab(text: 'Referrals'),
                    Tab(text: 'Products'),
                    Tab(text: 'Details'),
                  ],
                ),
              ],
            ),
          ),
          // Content
          Expanded(
            child: TabBarView(
              controller: _tabController,
          children: [
                _buildLoansTab(),
                _buildReferralsTab(),
                _buildProductsTab(),
                _buildDetailsTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoansTab() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final activeLoans = _loans.where((loan) => loan['status'] == 'Active').length;
    final completedLoans = _loans.where((loan) => loan['status'] == 'Completed').length;
    final outstanding = _loans
        .where((loan) => loan['status'] == 'Active')
        .fold<double>(0, (sum, loan) => sum + (loan['remaining'] as num).toDouble());

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Search Bar
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFF16202A),
              borderRadius: BorderRadius.circular(8),
            ),
            child: TextField(
              controller: _searchController,
              style: const TextStyle(color: const Color(0xFFFFFFFF)),
              decoration: InputDecoration(
                hintText: 'Search by name or loan ID...',
                hintStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                prefixIcon: Icon(Icons.search, color: Color(0xFFFFFFFF).withOpacity(0.7)),
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ),
          const SizedBox(height: 20),
          // Summary Cards
          Row(
            children: [
              Expanded(child: _buildSummaryCard('Active Loans', activeLoans.toString(), Icons.attach_money)),
              const SizedBox(width: 12),
              Expanded(child: _buildSummaryCard('Outstanding', '₹${(outstanding / 1000).toStringAsFixed(0)}K', Icons.currency_rupee)),
              const SizedBox(width: 12),
              Expanded(child: _buildSummaryCard('Completed', completedLoans.toString(), Icons.calendar_today)),
            ],
          ),
          const SizedBox(height: 20),
          // Loans List
          ..._loans.where((loan) {
            if (_searchQuery.isEmpty) return true;
            return loan['name'].toString().toLowerCase().contains(_searchQuery.toLowerCase()) ||
                   loan['id'].toString().toLowerCase().contains(_searchQuery.toLowerCase());
          }).map((loan) => _buildLoanCard(loan)),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(String title, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF12202B),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Icon(icon, color: Colors.cyanAccent, size: 24),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              color: const Color(0xFFFFFFFF),
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            title,
            style: TextStyle(
              color: Color(0xFFFFFFFF).withOpacity(0.7),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoanCard(Map<String, dynamic> loan) {
    final isActive = loan['status'] == 'Active';
    final isApproved = loan['isApproved'] == true;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF12202B),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  loan['name'],
                  style: const TextStyle(
                    color: const Color(0xFFFFFFFF),
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: isActive ? Colors.green : Colors.orange,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  loan['status'],
                  style: const TextStyle(
                    color: const Color(0xFFFFFFFF),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'ID: ${loan['id']}',
            style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7), fontSize: 14),
          ),
          if (isActive) ...[
            const SizedBox(height: 12),
            _buildLoanDetail('Loan Amount', '₹${(loan['loanAmount'] / 1000).toStringAsFixed(0)}K'),
            _buildLoanDetail('Remaining', '₹${(loan['remaining'] / 1000).toStringAsFixed(0)}K'),
            _buildLoanDetail('Monthly Payment', '₹${(loan['monthlyPayment'] / 1000).toStringAsFixed(0)}K'),
            _buildLoanDetail('Next Payment', loan['nextPayment']),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
            Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _showLoanDetails(loan),
                  icon: const Icon(Icons.description, size: 16),
                  label: const Text('Details'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: const Color(0xFFFFFFFF),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              if (isApproved)
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _showDocumentUpload(loan),
                    icon: const Icon(Icons.upload, size: 16),
                    label: const Text('Upload'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: const Color(0xFFFFFFFF),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLoanDetail(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7), fontSize: 12),
            ),
          ),
          Text(
            value,
            style: const TextStyle(color: const Color(0xFFFFFFFF), fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildReferralsTab() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _showReferralForm,
                  icon: const Icon(Icons.person_add),
                  label: const Text('Refer New Loan'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.cyanAccent,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Text(
            'Your Referrals',
            style: TextStyle(
              color: const Color(0xFFFFFFFF),
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          ..._referrals.map((referral) => _buildReferralCard(referral)),
        ],
      ),
    );
  }

  Widget _buildReferralCard(Map<String, dynamic> referral) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF12202B),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  referral['name'],
                  style: const TextStyle(
                    color: const Color(0xFFFFFFFF),
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.blue,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  referral['status'],
                  style: const TextStyle(
                    color: const Color(0xFFFFFFFF),
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Amount: ₹${(referral['amount'] / 1000).toStringAsFixed(0)}K',
            style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7), fontSize: 14),
          ),
          Text(
            'Date: ${referral['date']}',
            style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7), fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildProductsTab() {
    return const MerchantProductsScreen();
  }

  Widget _buildDetailsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Merchant Information Section
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF12202B),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Merchant Information',
                      style: TextStyle(
                        color: const Color(0xFFFFFFFF),
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    ElevatedButton(
                      onPressed: _editMerchantDetails,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.cyanAccent,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      ),
                      child: const Text('Edit'),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                _buildDetailField('Shop Name', _merchantDetails['business_nam'] ?? ''),
                _buildDetailField('Business Type', _merchantDetails['business_type'] ?? ''),
                _buildDetailField('Business Address', _merchantDetails['business_addr'] ?? ''),
                _buildDetailField('GST Number', _merchantDetails['gst_number'] ?? ''),
                _buildDetailField('PAN Number', _merchantDetails['business_pan'] ?? ''),
              ],
            ),
          ),
          const SizedBox(height: 20),
          // Banking Information Section
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF12202B),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Banking Information',
                      style: TextStyle(
                        color: const Color(0xFFFFFFFF),
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    ElevatedButton(
                      onPressed: _editBankingDetails,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.cyanAccent,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      ),
                      child: const Text('Edit'),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                _buildDetailField('Bank Name', _merchantDetails['bank_name'] ?? ''),
                _buildDetailField('Account Number', _merchantDetails['account_numl'] ?? ''),
                _buildDetailField('IFSC Code', _merchantDetails['ifsc_code'] ?? ''),
              ],
            ),
          ),
          const SizedBox(height: 20),
          // Logout Section
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF12202B),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Account Actions',
                  style: TextStyle(
                    color: const Color(0xFFFFFFFF),
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _logout,
                    icon: const Icon(Icons.logout),
                    label: const Text('Logout'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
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
          ),
        ],
      ),
    );
  }

  Widget _buildDetailField(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Color(0xFFFFFFFF).withOpacity(0.7),
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: const Color(0xFFFFFFFF),
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _loadMerchantDetails() async {
    try {
      final currentUser = context.read<AppState>().currentUser;
      if (currentUser != null) {
        final merchantDetails = await _supabaseService.getMerchantDetails(currentUser.id);
        if (merchantDetails != null) {
          setState(() {
            _merchantDetails = merchantDetails;
          });
        }
      }
    } catch (e) {
      debugPrint('Error loading merchant details: $e');
    }
  }

  void _editMerchantDetails() {
    final shopNameController = TextEditingController(text: _merchantDetails['business_nam'] ?? '');
    final businessTypeController = TextEditingController(text: _merchantDetails['business_type'] ?? '');
    final businessAddressController = TextEditingController(text: _merchantDetails['business_addr'] ?? '');
    final gstController = TextEditingController(text: _merchantDetails['gst_number'] ?? '');
    final panController = TextEditingController(text: _merchantDetails['business_pan'] ?? '');
    final bankNameController = TextEditingController(text: _merchantDetails['bank_name'] ?? '');
    final accountController = TextEditingController(text: _merchantDetails['account_numl'] ?? '');
    final ifscController = TextEditingController(text: _merchantDetails['ifsc_code'] ?? '');
    final websiteController = TextEditingController(text: _merchantDetails['website_url'] ?? '');
    final emailController = TextEditingController(text: _merchantDetails['email'] ?? '');
    final nameController = TextEditingController(text: _merchantDetails['name'] ?? '');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF0C1620),
        title: const Text('Edit Merchant Information', style: TextStyle(color: const Color(0xFFFFFFFF))),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: shopNameController,
                decoration: InputDecoration(
                  labelText: 'Shop Name',
                  labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  filled: true,
                  fillColor: Color(0xFF16202A),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: businessTypeController,
                decoration: InputDecoration(
                  labelText: 'Business Type',
                  labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  filled: true,
                  fillColor: Color(0xFF16202A),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: businessAddressController,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Business Address',
                  labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  filled: true,
                  fillColor: Color(0xFF16202A),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: gstController,
                decoration: InputDecoration(
                  labelText: 'GST Number',
                  labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  filled: true,
                  fillColor: Color(0xFF16202A),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: panController,
                decoration: InputDecoration(
                  labelText: 'PAN Number',
                  labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  filled: true,
                  fillColor: Color(0xFF16202A),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: bankNameController,
                decoration: InputDecoration(
                  labelText: 'Bank Name',
                  labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  filled: true,
                  fillColor: Color(0xFF16202A),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: accountController,
                decoration: InputDecoration(
                  labelText: 'Account Number',
                  labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  filled: true,
                  fillColor: Color(0xFF16202A),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ifscController,
                decoration: InputDecoration(
                  labelText: 'IFSC Code',
                  labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  filled: true,
                  fillColor: Color(0xFF16202A),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: websiteController,
                decoration: InputDecoration(
                  labelText: 'Website URL',
                  labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  filled: true,
                  fillColor: Color(0xFF16202A),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: emailController,
                decoration: InputDecoration(
                  labelText: 'Email',
                  labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  filled: true,
                  fillColor: Color(0xFF16202A),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: 'Name',
                  labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  filled: true,
                  fillColor: Color(0xFF16202A),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                final currentUser = context.read<AppState>().currentUser;
                if (currentUser != null) {
                  // Update merchant details in Supabase
                  await _supabaseService.updateMerchantDetails(
                    currentUser.id,
                    shopName: shopNameController.text.trim(),
                    businessType: businessTypeController.text.trim(),
                    businessAddress: businessAddressController.text.trim(),
                    gstNumber: gstController.text.trim(),
                    panNumber: panController.text.trim(),
                    bankName: bankNameController.text.trim(),
                    accountNumber: accountController.text.trim(),
                    ifscCode: ifscController.text.trim(),
                    websiteUrl: websiteController.text.trim(),
                    email: emailController.text.trim(),
                    name: nameController.text.trim(),
                  );
                  
                  // Update local state immediately
                  setState(() {
                    _merchantDetails = {
                      'business_nam': shopNameController.text.trim(),
                      'business_type': businessTypeController.text.trim(),
                      'business_addr': businessAddressController.text.trim(),
                      'gst_number': gstController.text.trim(),
                      'business_pan': panController.text.trim(),
                      'bank_name': bankNameController.text.trim(),
                      'account_numl': accountController.text.trim(),
                      'ifsc_code': ifscController.text.trim(),
                      'website_url': websiteController.text.trim(),
                      'email': emailController.text.trim(),
                      'name': nameController.text.trim(),
                    };
                  });
                  
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Merchant details updated successfully!'),
                      backgroundColor: Colors.green,
                    ),
                  );
                  Navigator.pop(context);
                }
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Error updating details: $e'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.cyanAccent, foregroundColor: Colors.black),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _editBankingDetails() {
    final bankNameController = TextEditingController(text: _merchantDetails['bank_name'] ?? '');
    final accountController = TextEditingController(text: _merchantDetails['account_numl'] ?? '');
    final ifscController = TextEditingController(text: _merchantDetails['ifsc_code'] ?? '');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF0C1620),
        title: const Text('Edit Banking Details', style: TextStyle(color: const Color(0xFFFFFFFF))),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: bankNameController,
              decoration: InputDecoration(
                labelText: 'Bank Name',
                labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                filled: true,
                fillColor: Color(0xFF16202A),
              ),
              style: const TextStyle(color: const Color(0xFFFFFFFF)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: accountController,
              decoration: InputDecoration(
                labelText: 'Account Number',
                labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                filled: true,
                fillColor: Color(0xFF16202A),
              ),
              style: const TextStyle(color: const Color(0xFFFFFFFF)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ifscController,
              decoration: InputDecoration(
                labelText: 'IFSC Code',
                labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                filled: true,
                fillColor: Color(0xFF16202A),
              ),
              style: const TextStyle(color: const Color(0xFFFFFFFF)),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                final currentUser = context.read<AppState>().currentUser;
                if (currentUser != null) {
                  // Update banking details in Supabase
                  await _supabaseService.updateMerchantDetails(
                    currentUser.id,
                    shopName: _merchantDetails['business_nam'] ?? '',
                    businessType: _merchantDetails['business_type'] ?? '',
                    businessAddress: _merchantDetails['business_addr'] ?? '',
                    gstNumber: _merchantDetails['gst_number'] ?? '',
                    panNumber: _merchantDetails['business_pan'] ?? '',
                    bankName: bankNameController.text.trim(),
                    accountNumber: accountController.text.trim(),
                    ifscCode: ifscController.text.trim(),
                    websiteUrl: _merchantDetails['website_url'] ?? '',
                    email: _merchantDetails['email'] ?? '',
                    name: _merchantDetails['name'] ?? '',
                  );
                  
                  // Update local state immediately
                  setState(() {
                    _merchantDetails['bank_name'] = bankNameController.text.trim();
                    _merchantDetails['account_numl'] = accountController.text.trim();
                    _merchantDetails['ifsc_code'] = ifscController.text.trim();
                  });
                  
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Banking details updated successfully!'),
                      backgroundColor: Colors.green,
                    ),
                  );
                  Navigator.pop(context);
                }
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Error updating banking details: $e'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.cyanAccent, foregroundColor: Colors.black),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _editAdditionalDetails() {
    final websiteController = TextEditingController(text: _merchantDetails['website_url'] ?? '');
    final emailController = TextEditingController(text: _merchantDetails['email'] ?? '');
    final nameController = TextEditingController(text: _merchantDetails['name'] ?? '');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF0C1620),
        title: const Text('Edit Additional Details', style: TextStyle(color: const Color(0xFFFFFFFF))),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: websiteController,
              decoration: InputDecoration(
                labelText: 'Website URL',
                labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                filled: true,
                fillColor: Color(0xFF16202A),
              ),
              style: const TextStyle(color: const Color(0xFFFFFFFF)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: emailController,
              decoration: InputDecoration(
                labelText: 'Email',
                labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                filled: true,
                fillColor: Color(0xFF16202A),
              ),
              style: const TextStyle(color: const Color(0xFFFFFFFF)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameController,
              decoration: InputDecoration(
                labelText: 'Name',
                labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                filled: true,
                fillColor: Color(0xFF16202A),
              ),
              style: const TextStyle(color: const Color(0xFFFFFFFF)),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                final currentUser = context.read<AppState>().currentUser;
                if (currentUser != null) {
                  // Update additional details in Supabase
                  await _supabaseService.updateMerchantDetails(
                    currentUser.id,
                    shopName: _merchantDetails['business_nam'] ?? '',
                    businessType: _merchantDetails['business_type'] ?? '',
                    businessAddress: _merchantDetails['business_addr'] ?? '',
                    gstNumber: _merchantDetails['gst_number'] ?? '',
                    panNumber: _merchantDetails['business_pan'] ?? '',
                    bankName: _merchantDetails['bank_name'] ?? '',
                    accountNumber: _merchantDetails['account_numl'] ?? '',
                    ifscCode: _merchantDetails['ifsc_code'] ?? '',
                    websiteUrl: websiteController.text.trim(),
                    email: emailController.text.trim(),
                    name: nameController.text.trim(),
                  );
                  
                  // Update local state immediately
                  setState(() {
                    _merchantDetails['website_url'] = websiteController.text.trim();
                    _merchantDetails['email'] = emailController.text.trim();
                    _merchantDetails['name'] = nameController.text.trim();
                  });
                  
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Additional details updated successfully!'),
                      backgroundColor: Colors.green,
                    ),
                  );
                  Navigator.pop(context);
                }
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Error updating additional details: $e'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.cyanAccent, foregroundColor: Colors.black),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showLoanDetails(Map<String, dynamic> loan) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF0C1620),
        title: Text(
          'Loan Details - ${loan['name']}',
          style: const TextStyle(color: const Color(0xFFFFFFFF)),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDetailRow('Loan ID', loan['id']),
            _buildDetailRow('Status', loan['status']),
            _buildDetailRow('Loan Amount', '₹${(loan['loanAmount'] / 1000).toStringAsFixed(0)}K'),
            if (loan['status'] == 'Active') ...[
              _buildDetailRow('Remaining', '₹${(loan['remaining'] / 1000).toStringAsFixed(0)}K'),
              _buildDetailRow('Monthly Payment', '₹${(loan['monthlyPayment'] / 1000).toStringAsFixed(0)}K'),
              _buildDetailRow('Next Payment', loan['nextPayment']),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Close', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(color: const Color(0xFFFFFFFF)),
            ),
          ),
        ],
      ),
    );
  }

  void _showReferralForm() {
    // Navigate to referral loan application screen
    Navigator.pushNamed(
      context,
      Routes.referralLoanApplication,
      arguments: {
        'loanAmount': 0.0,
        'tenureMonths': 12,
      },
    );
  }

  void _showDocumentUpload(Map<String, dynamic> loan) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF0C1620),
        title: Text(
          'Upload Documents - ${loan['name']}',
          style: const TextStyle(color: const Color(0xFFFFFFFF)),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDocumentUploadItem('PAN Card', Icons.credit_card, loan['name']),
              _buildDocumentUploadItem('Aadhaar Card', Icons.badge, loan['name']),
              _buildDocumentUploadItem('Bank Statement', Icons.account_balance, loan['name']),
              _buildDocumentUploadItem('Salary Slip', Icons.receipt, loan['name']),
              _buildDocumentUploadItem('Address Proof', Icons.home, loan['name']),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Close', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
          ),
        ],
      ),
    );
  }

  Widget _buildDocumentUploadItem(String title, IconData icon, String applicantName) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF16202A),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.cyanAccent),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(color: const Color(0xFFFFFFFF)),
            ),
          ),
          ElevatedButton(
            onPressed: () => _pickDocument(title, applicantName),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: const Color(0xFFFFFFFF),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            ),
            child: const Text('Upload'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDocument(String documentType, String applicantName) async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(source: ImageSource.gallery);
      
      if (image != null) {
        final supabaseService = SupabaseService();
        final file = File(image.path);
        final publicUrl = await supabaseService.uploadDocument(
          file,
          '${documentType}_${DateTime.now().millisecondsSinceEpoch}.jpg',
          applicantName,
        );
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('$documentType uploaded successfully for $applicantName!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to upload $documentType: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _logout() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF0C1620),
        title: const Text('Logout', style: TextStyle(color: const Color(0xFFFFFFFF))),
        content: Text(
          'Are you sure you want to logout?', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
          ),
          ElevatedButton(
            onPressed: () async {
              // Clear user session
              await context.read<AppState>().logout();
              // Navigate to login screen
              if (mounted) {
                Navigator.pushNamedAndRemoveUntil(
                  context,
                  Routes.login,
                  (route) => false,
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: const Color(0xFFFFFFFF),
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
  }
}