import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../data/supabase_service.dart';
import '../../services/notification_service.dart';

class AllApplicationsScreen extends StatefulWidget {
  const AllApplicationsScreen({super.key});

  @override
  State<AllApplicationsScreen> createState() => _AllApplicationsScreenState();
}

class _AllApplicationsScreenState extends State<AllApplicationsScreen> {
  String _selectedFilter = 'All';
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _applications = [];
  bool _isLoading = true;
  final SupabaseService _supabaseService = SupabaseService();

  @override
  void initState() {
    super.initState();
    _loadApplications();
  }

  Future<void> _loadApplications() async {
    setState(() {
      _isLoading = true;
    });

    try {
      debugPrint('🔄 Loading loan applications...');
      final applications = await _supabaseService.fetchAllLoanApplications();
      debugPrint('📊 Fetched ${applications.length} applications');
      
      if (applications.isNotEmpty) {
        debugPrint('📋 First application: ${applications.first}');
      } else {
        debugPrint('⚠️ No applications found in database');
      }
      
      setState(() {
        _applications = applications;
        _isLoading = false;
      });
      debugPrint('✅ Applications loaded successfully');
    } catch (e) {
      debugPrint('❌ Error loading applications: $e');
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading applications: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  List<Map<String, dynamic>> get _filteredApplications {
    debugPrint('🔍 _filteredApplications called - _applications.length: ${_applications.length}');
    debugPrint('🔍 _selectedFilter: $_selectedFilter, searchTerm: "${_searchController.text}"');
    
    final searchTerm = _searchController.text.toLowerCase();
    final filtered = _applications.where((app) {
      // Updated search to match the actual data structure
      final matchesSearch = app['name']?.toString().toLowerCase().contains(searchTerm) == true ||
          app['email']?.toString().toLowerCase().contains(searchTerm) == true ||
          app['pan_number']?.toString().toLowerCase().contains(searchTerm) == true ||
          app['bank_name']?.toString().toLowerCase().contains(searchTerm) == true ||
          app['product_name']?.toString().toLowerCase().contains(searchTerm) == true;
      
      final matchesFilter = _selectedFilter == 'All' || app['status'] == _selectedFilter;
      
      debugPrint('🔍 App: ${app['name']}, matchesSearch: $matchesSearch, matchesFilter: $matchesFilter');
      return matchesSearch && matchesFilter;
    }).toList();
    
    debugPrint('🔍 _filteredApplications result: ${filtered.length} items');
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    debugPrint('🏗️ Building AllApplicationsScreen - _applications.length: ${_applications.length}, _filteredApplications.length: ${_filteredApplications.length}');
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'All Applications',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                color: const Color(0xFFFFFFFF),
              ),
            ),
            Text(
              'Manage and review loan applications',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: const Color(0xFFFFFFFF).withOpacity(0.8),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFFD4AF37),
        foregroundColor: const Color(0xFFFFFFFF),
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back, color: Color(0xFFFFFFFF)),
        ),
        actions: [
          IconButton(
            onPressed: () => _showFilterDialog(),
            icon: const Icon(Icons.filter_list, color: Color(0xFFFFFFFF)),
          ),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.all(16),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF1F1F1F),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                style: GoogleFonts.inter(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Search applications...',
                  hintStyle: GoogleFonts.inter(color: Colors.grey.shade400),
                  prefixIcon: Icon(Icons.search, color: Colors.grey.shade400),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
            ),
          ),
          
          // Filter Chips
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _buildFilterChip('All'),
                  _buildFilterChip('Pending'),
                  _buildFilterChip('Approved'),
                  _buildFilterChip('Rejected'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          
          // Applications List
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFD4AF37)),
                    ),
                  )
                : _filteredApplications.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.assignment_outlined,
                              size: 64,
                              color: Colors.grey.shade700,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No applications found',
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _filteredApplications.length,
                        itemBuilder: (context, index) {
                          final app = _filteredApplications[index];
                          return _buildApplicationCard(app);
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String filter) {
    final isSelected = _selectedFilter == filter;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(filter),
        selected: isSelected,
        onSelected: (_) => setState(() => _selectedFilter = filter),
        backgroundColor: const Color(0xFF1F1F1F),
        selectedColor: const Color(0xFFD4AF37),
        labelStyle: GoogleFonts.inter(
          color: isSelected ? Colors.white : Colors.white70,
          fontWeight: FontWeight.w500,
        ),
        side: BorderSide(
          color: isSelected ? const Color(0xFFD4AF37) : Colors.grey.shade300,
        ),
      ),
    );
  }

  Widget _buildApplicationCard(Map<String, dynamic> app) {
    Color statusColor;
    Color statusBgColor;
    switch (app['status']) {
      case 'approved':
        statusColor = Colors.green.shade700;
        statusBgColor = Colors.green.shade50;
        break;
      case 'pending':
        statusColor = Colors.orange.shade800;
        statusBgColor = Colors.orange.shade50;
        break;
      case 'rejected':
        statusColor = Colors.red.shade700;
        statusBgColor = Colors.red.shade50;
        break;
      default:
        statusColor = Colors.grey.shade700;
        statusBgColor = Colors.grey.shade100;
    }

    final applicantName = app['name'] ?? 'Unknown Applicant';
    final applicantEmail = app['email'] ?? 'No Email';
    final loanAmount = app['loan_amount']?.toString() ?? '0';
    final tenure = app['tenure_months']?.toString() ?? '0';
    
    // Try to get merchant name from joined data, fallback to merchant ID
    String referrerName = 'Unknown Merchant';
    if (app['merchants'] != null) {
      final merchant = app['merchants'] as Map<String, dynamic>;
      referrerName = merchant['full_name'] ?? merchant['email'] ?? 'Unknown Merchant';
    } else if (app['merchant_id'] != null) {
      // Check if it's the default system merchant ID for general applications
      if (app['merchant_id'] == '00000000-0000-0000-0000-000000000000') {
        referrerName = 'Direct Application';
      } else {
        referrerName = 'Merchant ID: ${app['merchant_id']}';
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF1F1F1F),
        borderRadius: BorderRadius.circular(12),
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
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Loan Application #${app['id']?.toString().substring(0, 8) ?? 'N/A'}',
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFFFFFFF),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Applicant: $applicantName',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFFFFFFFF),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Email: $applicantEmail',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Referred by: $referrerName',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: const Color(0xFFD4AF37),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: statusBgColor,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: statusColor.withOpacity(0.2),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    app['status']?.toString().toUpperCase() ?? 'PENDING',
                    style: GoogleFonts.inter(
                      color: statusColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildInfoItem('Loan Amount', '₹$loanAmount'),
                ),
                Expanded(
                  child: _buildInfoItem('Tenure', '$tenure months'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildInfoItem('PAN', app['pan_number'] ?? 'N/A'),
                ),
                Expanded(
                  child: _buildInfoItem('Bank', app['bank_name'] ?? 'N/A'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildInfoItem('Applied', _formatDate(app['created_at'])),
                ),
                Expanded(
                  child: _buildInfoItem('IFSC', app['ifsc_code'] ?? 'N/A'),
                ),
              ],
            ),
            
            // Document Verification Section
            if (app['status'] == 'pending') ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue.withOpacity(0.1)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '📄 Document Verification',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue.shade700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildDocumentVerification(app),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _viewApplication(app),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: const Color(0xFFD4AF37).withOpacity(0.5)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      foregroundColor: const Color(0xFFFFFFFF),
                    ),
                    child: Text(
                      'View Details',
                      style: GoogleFonts.inter(fontWeight: FontWeight.w500),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => _processApplication(app),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFD4AF37),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      app['status'] == 'pending' ? 'Process' : 'Update',
                      style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
            ],
          ),
        ),
    );
  }

  Widget _buildInfoItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12,
            color: Colors.grey.shade400,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 14,
            color: const Color(0xFFFFFFFF),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  String _formatDate(String? dateString) {
    if (dateString == null) return 'N/A';
    try {
      final date = DateTime.parse(dateString);
      return '${date.day}/${date.month}/${date.year}';
    } catch (e) {
      return 'N/A';
    }
  }

  void _viewApplication(Map<String, dynamic> app) {
    final applicantName = app['name'] ?? 'Unknown Applicant';
    final applicantEmail = app['email'] ?? 'No Email';
    final applicantPhone = app['phone'] ?? 'No Phone';
    
    // Try to get merchant name from joined data, fallback to merchant ID
    String referrerName = 'Unknown Merchant';
    if (app['merchants'] != null) {
      final merchant = app['merchants'] as Map<String, dynamic>;
      referrerName = merchant['full_name'] ?? merchant['email'] ?? 'Unknown Merchant';
    } else if (app['merchant_id'] != null) {
      // Check if it's the default system merchant ID for general applications
      if (app['merchant_id'] == '00000000-0000-0000-0000-000000000000') {
        referrerName = 'Direct Application';
      } else {
        referrerName = 'Merchant ID: ${app['merchant_id']}';
      }
    }
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1F1F1F),
        title: Text(
          'Loan Application Details',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            color: const Color(0xFFFFFFFF),
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
              // Application Info
              Text('Application Information', style: GoogleFonts.inter(color: const Color(0xFFFFFFFF), fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text('Application ID: ${app['id']}', style: GoogleFonts.inter(color: Colors.grey.shade600)),
            Text('Status: ${app['status']}', style: GoogleFonts.inter(color: Colors.grey.shade600)),
              Text('Applied: ${_formatDate(app['created_at'])}', style: GoogleFonts.inter(color: Colors.grey.shade600)),
              const SizedBox(height: 16),
              
              // Applicant Info
              Text('Applicant Information', style: GoogleFonts.inter(color: Colors.black87, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text('Name: $applicantName', style: GoogleFonts.inter(color: Colors.grey.shade600)),
              Text('Email: $applicantEmail', style: GoogleFonts.inter(color: Colors.grey.shade600)),
              Text('Phone: $applicantPhone', style: GoogleFonts.inter(color: Colors.grey.shade600)),
              const SizedBox(height: 16),
              
              // Loan Info
              Text('Loan Information', style: GoogleFonts.inter(color: Colors.black87, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text('Loan Amount: ₹${app['loan_amount']}', style: GoogleFonts.inter(color: Colors.grey.shade600)),
              Text('Tenure: ${app['tenure_months']} months', style: GoogleFonts.inter(color: Colors.grey.shade600)),
              const SizedBox(height: 16),
              
              // Banking Info
              Text('Banking Information', style: GoogleFonts.inter(color: Colors.black87, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text('PAN: ${app['pan_number']}', style: GoogleFonts.inter(color: Colors.grey.shade600)),
              Text('Aadhaar: ${app['aadhaar_number']}', style: GoogleFonts.inter(color: Colors.grey.shade600)),
              Text('Bank: ${app['bank_name']}', style: GoogleFonts.inter(color: Colors.grey.shade600)),
              Text('Account: ${app['account_number']}', style: GoogleFonts.inter(color: Colors.grey.shade600)),
              Text('IFSC: ${app['ifsc_code']}', style: GoogleFonts.inter(color: Colors.grey.shade600)),
              const SizedBox(height: 16),
              
              // Referrer Info
              Text('Referrer Information', style: GoogleFonts.inter(color: Colors.black87, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text('Referred by: $referrerName', style: GoogleFonts.inter(color: const Color(0xFFD4AF37), fontWeight: FontWeight.w500)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Close', style: GoogleFonts.inter(color: Colors.grey.shade600)),
          ),
        ],
      ),
    );
  }

  void _processApplication(Map<String, dynamic> app) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1F1F1F),
        title: Text(
          'Process Application',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            color: const Color(0xFFFFFFFF),
          ),
        ),
        content: Text(
          'Current Status: ${app['status']}\nWhat action would you like to take?', 
          style: GoogleFonts.inter(color: Colors.grey.shade600),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: GoogleFonts.inter(color: Colors.grey)),
          ),
          if (app['status'] == 'pending') ...[
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _updateApplicationStatus(app, 'approved');
              },
              child: Text('Approve', style: GoogleFonts.inter(color: Colors.green)),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _updateApplicationStatus(app, 'rejected');
              },
              child: Text('Reject', style: GoogleFonts.inter(color: Colors.red)),
            ),
          ] else if (app['status'] == 'approved' || app['status'] == 'accepted') ...[
             TextButton(
              onPressed: () {
                Navigator.pop(context);
                _updateApplicationStatus(app, 'verified');
              },
              child: Text('Verify', style: GoogleFonts.inter(color: Colors.blue)),
            ),
          ] else if (app['status'] == 'verified') ...[
             TextButton(
              onPressed: () {
                Navigator.pop(context);
                _updateApplicationStatus(app, 'loan_disbursed');
              },
              child: Text('Disburse', style: GoogleFonts.inter(color: const Color(0xFFD4AF37))),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _updateApplicationStatus(Map<String, dynamic> app, String status) async {
    try {
      final userId = app['user_id']; // Extract userId from the app object
      
      await _supabaseService.updateLoanApplicationStatus(
        app['id'],
        status,
        approvedBy: 'nbfc_admin', // You can get this from current user
      );
      
      // Send notification to applicant -- Wait, SupabaseService does this now internally if we pass the ID!
      // But _sendNotificationToApplicant is what the UI calls specifically for the 'notification sent' dialog.
      // We can keep it or let SupabaseService handle it. 
      // Actually, SupabaseService's notification logic is robust now.
      // But let's leave _sendNotificationToApplicant for strict confirmation UI if needed, 
      // OR better, trust SupabaseService and remove the duplicate call here to avoid double notifications?
      // No, _sendNotificationToApplicant in this file is just a wrapper around NotificationService.
      // AND SupabaseService is ALSO calling NotificationService.
      // WE SHOULD REMOVE THE DUPLICATE call to _sendNotificationToApplicant here if SupabaseService does it.
      // However, the UI dialog "Notification Sent" relies on this method?
      // Let's look at lines 715+ of this file. It shows a dialog "Notification Sent".
      // If I remove _sendNotificationToApplicant, I lose that UI feedback.
      // BUT if I keep it, I send TWO notifications.
      
      // DECISION: 
      // 1. SupabaseService.updateLoanApplicationStatus NOW sends notifications internally (I added that logic).
      // 2. So I should REMOVE the explicit call to _sendNotificationToApplicant(app, status) here.
      // 3. BUT I should keep the SUCCESS UI (ScaffoldMessenger/Dialog).
      
      // Let's just update the call to SupabaseService first.
      
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Application $status successfully'),
          backgroundColor: status == 'approved' ? Colors.green : Colors.red,
        ),
      );
      _loadApplications(); // Reload the list
      
      // Optional: Show a specific dialog saying "Notification Sent via Backend"
    }
  } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update application: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _sendNotificationToApplicant(Map<String, dynamic> app, String status) async {
    try {
      final loanAmount = (app['loan_amount'] as num?)?.toDouble() ?? 0.0;
      final userId = app['user_id']?.toString();
      
      // CRITICAL: Check if User ID is missing
      if (userId == null || userId == 'null' || userId.isEmpty) {
        if (mounted) {
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Cannot Send Notification'),
              content: const Text('This application record is missing a User ID.\n\nThe system cannot identify who to notify.'),
              actions: [
                TextButton(child: const Text('OK'), onPressed: () => Navigator.pop(context)),
              ],
            ),
          );
        }
        return;
      }
      
      if (status == 'approved' || status == 'accepted') {
        await NotificationService.sendLoanApprovedNotification(
          loanId: app['id'],
          loanAmount: loanAmount,
          approvalDate: DateTime.now().toIso8601String(),
        );
        // Also send Accepted notification
        await NotificationService.sendLoanAcceptedNotification(
          loanId: app['id'],
          loanAmount: loanAmount,
        );
      } else if (status == 'rejected') {
        // Get rejection reason from the application or use a default
        final rejectionReason = app['rejection_reason'] ?? 'Application did not meet the required criteria';
        
        await NotificationService.sendLoanRejectedNotification(
          loanId: app['id'],
          loanAmount: loanAmount,
          rejectionReason: rejectionReason,
          rejectedBy: 'NBFC Admin',
        );
      } else if (status == 'verified') {
        await NotificationService.sendLoanVerifiedNotification(
          loanId: app['id'],
          loanAmount: loanAmount,
        );
      } else if (status == 'loan_disbursed' || status == 'disbursed') {
        await NotificationService.sendLoanDisbursedNotification(
          loanId: app['id'],
          loanAmount: loanAmount,
        );
      }
      
      debugPrint('✅ Notification sent to applicant: ${app['email']}, Status: $status');
      
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Notification Sent'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Status: $status'),
                const SizedBox(height: 8),
                Text('User ID: $userId'),
                const SizedBox(height: 8),
                const Text('The user should see this in their Notifications tab.', style: TextStyle(fontStyle: FontStyle.italic)),
              ],
            ),
            actions: [
              TextButton(child: const Text('OK'), onPressed: () => Navigator.pop(context)),
            ],
          ),
        );
      }
    } catch (e) {
      debugPrint('❌ Error sending notification: $e');
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Notification Failed'),
            content: Text('Error: $e'),
            actions: [
              TextButton(child: const Text('OK'), onPressed: () => Navigator.pop(context)),
            ],
          ),
        );
      }
    }
  }

  Widget _buildDocumentVerification(Map<String, dynamic> app) {
    final documents = [
      {'name': 'Aadhaar Card', 'url': app['aadhaar_document_url']},
      {'name': 'PAN Card', 'url': app['pan_document_url']},
      {'name': 'Salary Slip', 'url': app['salary_slip_document_url']},
      {'name': 'Bank Statement', 'url': app['bank_statement_document_url']},
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: documents.map((doc) {
        final hasDocument = doc['url'] != null && doc['url'].toString().isNotEmpty;
        return GestureDetector(
          onTap: hasDocument ? () => _viewDocument(doc['url']) : null,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: hasDocument ? Colors.green.withOpacity(0.2) : Colors.red.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: hasDocument ? Colors.green : Colors.red,
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  hasDocument ? Icons.check_circle : Icons.error,
                  color: hasDocument ? Colors.green : Colors.red,
                  size: 16,
                ),
                const SizedBox(width: 4),
                Text(
                  doc['name'],
                  style: TextStyle(
                    color: hasDocument ? Colors.green : Colors.red,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (hasDocument) ...[
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.visibility,
                    color: Colors.blue,
                    size: 14,
                  ),
                ],
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  void _viewDocument(String? documentUrl) {
    if (documentUrl == null || documentUrl.isEmpty) return;
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFFFFFFFF),
        title: Text(
          'Document Viewer',
          style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: Colors.black87),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Document URL:', style: GoogleFonts.inter(color: Colors.black87),
            ),
            const SizedBox(height: 8),
            SelectableText(
              documentUrl,
              style: GoogleFonts.inter(color: Colors.blue),
            ),
            const SizedBox(height: 16),
            Text(
              'Click the URL to view the document in your browser.', 
              style: GoogleFonts.inter(color: Colors.grey.shade600, fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Close', style: GoogleFonts.inter(color: Colors.grey.shade600)),
          ),
        ],
      ),
    );
  }

  void _showFilterDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFFFFFFFF),
        title: Text('Filter Applications', style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: Colors.black87)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text('All', style: GoogleFonts.inter(color: Colors.black87)),
              leading: Radio<String>(
                value: 'All',
                groupValue: _selectedFilter,
                activeColor: const Color(0xFFD4AF37),
                onChanged: (value) {
                  setState(() => _selectedFilter = value!);
                  Navigator.pop(context);
                },
              ),
            ),
            ListTile(
              title: Text('Pending', style: GoogleFonts.inter(color: Colors.black87)),
              leading: Radio<String>(
                value: 'pending',
                groupValue: _selectedFilter,
                activeColor: const Color(0xFFD4AF37),
                onChanged: (value) {
                  setState(() => _selectedFilter = value!);
                  Navigator.pop(context);
                },
              ),
            ),
            ListTile(
              title: Text('Approved', style: GoogleFonts.inter(color: Colors.black87)),
              leading: Radio<String>(
                value: 'approved',
                groupValue: _selectedFilter,
                activeColor: const Color(0xFFD4AF37),
                onChanged: (value) {
                  setState(() => _selectedFilter = value!);
                  Navigator.pop(context);
                },
              ),
            ),
            ListTile(
              title: Text('Rejected', style: GoogleFonts.inter(color: Colors.black87)),
              leading: Radio<String>(
                value: 'rejected',
                groupValue: _selectedFilter,
                activeColor: const Color(0xFFD4AF37),
                onChanged: (value) {
                  setState(() => _selectedFilter = value!);
                  Navigator.pop(context);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}



