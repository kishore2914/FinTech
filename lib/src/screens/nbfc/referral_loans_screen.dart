import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../data/supabase_service.dart';
import '../../services/notification_service.dart';
import 'package:intl/intl.dart'; // For currency formatting
import 'package:url_launcher/url_launcher.dart'; // For opening document URLs

class ReferralLoansScreen extends StatefulWidget {
  const ReferralLoansScreen({super.key});

  @override
  State<ReferralLoansScreen> createState() => _ReferralLoansScreenState();
}

class _ReferralLoansScreenState extends State<ReferralLoansScreen> {
  String _selectedFilter = 'All';
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _referralLoans = [];
  bool _isLoading = true;
  final SupabaseService _supabaseService = SupabaseService();

  @override
  void initState() {
    super.initState();
    _loadReferralLoans();
  }

  Future<void> _loadReferralLoans() async {
    setState(() {
      _isLoading = true;
    });

    try {
      debugPrint('🔄 Loading referral loan applications...');
      final loans = await _supabaseService.fetchAllReferralLoans();
      debugPrint('📊 Fetched ${loans.length} referral loans');

      if (loans.isNotEmpty) {
        debugPrint('📋 First referral loan: ${loans.first}');
      } else {
        debugPrint('⚠️ No referral loans found in database');
      }

      setState(() {
        _referralLoans = loans;
        _isLoading = false;
      });
      debugPrint('✅ Referral loans loaded successfully');
    } catch (e) {
      debugPrint('❌ Error loading referral loans: $e');
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading referral loans: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  List<Map<String, dynamic>> get _filteredReferralLoans {
    final searchTerm = _searchController.text.toLowerCase();
    return _referralLoans.where((loan) {
      final matchesSearch = loan['applicant_name']?.toString().toLowerCase().contains(searchTerm) == true ||
          loan['applicant_email']?.toString().toLowerCase().contains(searchTerm) == true ||
          loan['pan_number']?.toString().toLowerCase().contains(searchTerm) == true ||
          loan['bank_name']?.toString().toLowerCase().contains(searchTerm) == true ||
          (loan['users']?['full_name']?.toString().toLowerCase().contains(searchTerm) == true); // Check merchant name from joined data

      final matchesFilter = _selectedFilter == 'All' || loan['status'] == _selectedFilter.toLowerCase();

      return matchesSearch && matchesFilter;
    }).toList();
  }

  Future<void> _updateReferralLoanStatus(Map<String, dynamic> loan, String status, {String? rejectionReason}) async {
    try {
      final currentUserId = _supabaseService.getCurrentUserId();
      if (currentUserId == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Error: Could not get current user ID')),
          );
        }
        return;
      }

      await _supabaseService.updateReferralLoanStatus(
        loan['id'],
        status,
        rejectionReason: rejectionReason,
        approvedBy: status == 'approved' ? await currentUserId : null,
      );
      
      await _sendNotificationToApplicant(loan, status, rejectionReason: rejectionReason);
      _loadReferralLoans(); // Reload applications after update
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Referral loan ${loan['applicant_name']} ${status.toLowerCase()}!')),
        );
      }
    } catch (e) {
      debugPrint('❌ Error updating referral loan status: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error updating status: $e')),
        );
      }
    }
  }

  Future<void> _sendNotificationToApplicant(Map<String, dynamic> loan, String status, {String? rejectionReason}) async {
    try {
      final loanAmount = (loan['loan_amount'] as num?)?.toDouble() ?? 0.0;
      
      if (status == 'approved') {
        await NotificationService.sendLoanApprovedNotification(
          loanId: loan['id'],
          loanAmount: loanAmount,
          approvalDate: DateTime.now().toIso8601String(),
        );
      } else if (status == 'rejected') {
        await NotificationService.sendLoanRejectedNotification(
          loanId: loan['id'],
          loanAmount: loanAmount,
          rejectionReason: rejectionReason ?? 'Application did not meet the required criteria',
          rejectedBy: 'NBFC Admin',
        );
      }
      
      debugPrint('✅ Notification sent to applicant: ${loan['applicant_name']}');
    } catch (e) {
      debugPrint('❌ Error sending notification: $e');
    }
  }

  void _viewDocument(String? url) async {
    if (url != null && url.isNotEmpty) {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not open document: $url')),
          );
        }
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No document URL available')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F1724),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F1724),
        title: Text(
          'Referral Loans',
          style: GoogleFonts.poppins(
            color: const Color(0xFFFFFFFF),
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: const Color(0xFFFFFFFF)),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: const Color(0xFFFFFFFF)),
            onPressed: _loadReferralLoans,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Search Bar
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: TextField(
                controller: _searchController,
                onChanged: (value) => setState(() {}),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
                decoration: InputDecoration(
                  hintText: 'Search by applicant name, email, PAN, bank, or merchant...',
                  hintStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.54)),
                  prefixIcon: Icon(Icons.search, color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  filled: true,
                  fillColor: const Color(0xFF1A2C3B),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Colors.cyanAccent),
                  ),
                ),
              ),
            ),
            
            // Filter Chips
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildStatusChip('All'),
                    _buildStatusChip('Pending'),
                    _buildStatusChip('Approved'),
                    _buildStatusChip('Rejected'),
                  ],
                ),
              ),
            ),
            
            // Referral Loans List
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.cyanAccent),
                      ),
                    )
                  : _filteredReferralLoans.isEmpty
                      ? Center(
                          child: Text(
                            'No referral loans found',
                            style: TextStyle(fontSize: 16, color: Color(0xFFFFFFFF).withOpacity(0.7)),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(16.0),
                          itemCount: _filteredReferralLoans.length,
                          itemBuilder: (context, index) {
                            final loan = _filteredReferralLoans[index];
                            return _buildReferralLoanCard(loan);
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusChip(String status) {
    final isSelected = _selectedFilter == status;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4.0),
      child: ChoiceChip(
        label: Text(status),
        selected: isSelected,
        selectedColor: Colors.cyanAccent.withOpacity(0.2),
        labelStyle: TextStyle(
          color: isSelected ? Colors.cyanAccent : Colors.white70,
          fontWeight: FontWeight.w600,
        ),
        backgroundColor: const Color(0xFF1A2C3B),
        side: BorderSide(
          color: isSelected ? Colors.cyanAccent : Colors.transparent,
        ),
        onSelected: (selected) {
          setState(() {
            _selectedFilter = selected ? status : 'All';
          });
        },
      ),
    );
  }

  Widget _buildReferralLoanCard(Map<String, dynamic> loan) {
    final status = loan['status']?.toString() ?? 'pending';
    Color statusColor;
    switch (status) {
      case 'approved':
        statusColor = Colors.green;
        break;
      case 'rejected':
        statusColor = Colors.red;
        break;
      default:
        statusColor = Colors.orange;
    }

    final applicantName = loan['applicant_name'] ?? 'Unknown Applicant';
    final loanAmount = NumberFormat.currency(locale: 'en_IN', symbol: '₹').format(loan['requested_loan_amount'] ?? 0.0);
    final tenure = loan['tenure_months']?.toString() ?? '0';

    // Get merchant name from joined data (users table)
    String merchantName = 'Unknown Merchant';
    if (loan['users'] != null) {
      final merchant = loan['users'] as Map<String, dynamic>;
      merchantName = merchant['full_name'] ?? merchant['email'] ?? 'Unknown Merchant';
    } else if (loan['merchant_id'] != null) {
      merchantName = 'Merchant ID: ${loan['merchant_id']}';
    }

    return Card(
      color: const Color(0xFF1A2C3B),
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  applicantName,
                  style: GoogleFonts.poppins(
                    color: const Color(0xFFFFFFFF),
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    status.toUpperCase(),
                    style: TextStyle(color: statusColor, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Referred by: $merchantName',
              style: const TextStyle(color: Colors.cyanAccent, fontSize: 14),
            ),
            const SizedBox(height: 8),
            _buildInfoRow('Loan Amount', loanAmount),
            _buildInfoRow('Tenure', '$tenure months'),
            _buildInfoRow('Applied On', _formatDate(loan['created_at'])),
            const SizedBox(height: 16),
            if (status == 'pending') ...[
              _buildDocumentVerification(loan),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => _processReferralLoan(loan),
                    child: const Text('Process', style: TextStyle(color: Colors.cyanAccent)),
                  ),
                ],
              ),
            ],
            if (status != 'pending')
              Align(
                alignment: Alignment.bottomRight,
                child: TextButton(
                  onPressed: () => _viewReferralLoanDetails(loan),
                  child: const Text('View Details', style: TextStyle(color: Colors.cyanAccent)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7), fontSize: 13),
          ),
          Text(
            value,
            style: const TextStyle(color: const Color(0xFFFFFFFF), fontSize: 13, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  String _formatDate(String? dateString) {
    if (dateString == null) return 'N/A';
    try {
      final date = DateTime.parse(dateString);
      return DateFormat('dd/MM/yyyy').format(date);
    } catch (e) {
      return 'N/A';
    }
  }

  Widget _buildDocumentVerification(Map<String, dynamic> loan) {
    final documents = [
      {'name': 'Aadhaar Card', 'url': loan['aadhaar_document_url']},
      {'name': 'PAN Card', 'url': loan['pan_document_url']},
      {'name': 'Salary Slip', 'url': loan['salary_slip_document_url']},
      {'name': 'Bank Statement', 'url': loan['bank_statement_document_url']},
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Documents:', style: TextStyle(color: const Color(0xFFFFFFFF), fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Wrap(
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
                      doc['name']!,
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
        ),
      ],
    );
  }

  void _viewReferralLoanDetails(Map<String, dynamic> loan) {
    final currencyFormatter = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
    String merchantName = 'Unknown Merchant';
    if (loan['users'] != null) {
      final merchant = loan['users'] as Map<String, dynamic>;
      merchantName = merchant['full_name'] ?? merchant['email'] ?? 'Unknown Merchant';
    } else if (loan['merchant_id'] != null) {
      merchantName = 'Merchant ID: ${loan['merchant_id']}';
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF0C1620),
        title: const Text('Referral Loan Details', style: TextStyle(color: const Color(0xFFFFFFFF))),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailSectionTitle('Application Information'),
              _buildDetailInfoRow('Application ID', loan['id']),
              _buildDetailInfoRow('Status', loan['status']?.toUpperCase()),
              _buildDetailInfoRow('Applied', _formatDate(loan['created_at'])),
              if (loan['status'] == 'approved' && loan['approved_at'] != null)
                _buildDetailInfoRow('Approved On', _formatDate(loan['approved_at'])),
              if (loan['status'] == 'rejected' && loan['rejection_reason'] != null)
                _buildDetailInfoRow('Rejection Reason', loan['rejection_reason']),
              const SizedBox(height: 16),

              _buildDetailSectionTitle('Applicant Information'),
              _buildDetailInfoRow('Name', loan['applicant_name']),
              _buildDetailInfoRow('Email', loan['applicant_email']),
              _buildDetailInfoRow('Phone', loan['applicant_phone']),
              _buildDetailInfoRow('Address', loan['applicant_address']),
              const SizedBox(height: 16),

              _buildDetailSectionTitle('Financial Information'),
              _buildDetailInfoRow('Monthly Income', currencyFormatter.format(loan['monthly_income'] ?? 0.0)),
              _buildDetailInfoRow('Occupation', loan['occupation']),
              const SizedBox(height: 16),

              _buildDetailSectionTitle('Loan Details'),
              _buildDetailInfoRow('Requested Amount', currencyFormatter.format(loan['requested_loan_amount'] ?? 0.0)),
              _buildDetailInfoRow('Tenure', '${loan['tenure_months']} months'),
              _buildDetailInfoRow('Interest Rate', '0% APR (Referral Loan)'),
              const SizedBox(height: 16),

              _buildDetailSectionTitle('Banking Information'),
              _buildDetailInfoRow('PAN', loan['pan_number']),
              _buildDetailInfoRow('Aadhaar', loan['aadhaar_number']),
              _buildDetailInfoRow('Bank', loan['bank_name']),
              _buildDetailInfoRow('Account', loan['account_number']),
              _buildDetailInfoRow('IFSC', loan['ifsc_code']),
              const SizedBox(height: 16),

              _buildDetailSectionTitle('Referrer Information'),
              _buildDetailInfoRow('Referred by', merchantName),
              if (loan['users'] != null) ...[
                _buildDetailInfoRow('Merchant Email', (loan['users'] as Map<String, dynamic>)['email']),
                _buildDetailInfoRow('Merchant Phone', (loan['users'] as Map<String, dynamic>)['phone']),
              ],
              const SizedBox(height: 16),

              _buildDetailSectionTitle('Documents'),
              _buildDocumentVerification(loan), // Re-use document verification widget
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close', style: TextStyle(color: Colors.cyanAccent)),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: Text(
        title,
        style: const TextStyle(color: const Color(0xFFFFFFFF), fontSize: 16, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildDetailInfoRow(String label, String? value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$label: ',
            style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7), fontSize: 14),
          ),
          Expanded(
            child: Text(
              value ?? 'N/A',
              style: const TextStyle(color: const Color(0xFFFFFFFF), fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }

  void _processReferralLoan(Map<String, dynamic> loan) {
    final TextEditingController rejectionReasonController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF0C1620),
        title: const Text('Process Referral Loan', style: TextStyle(color: const Color(0xFFFFFFFF))),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'What action would you like to take?', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: rejectionReasonController,
              style: const TextStyle(color: const Color(0xFFFFFFFF)),
              decoration: InputDecoration(
                labelText: 'Rejection Reason (Optional)',
                labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                filled: true,
                fillColor: const Color(0xFF1A2C3B),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _updateReferralLoanStatus(loan, 'rejected', rejectionReason: rejectionReasonController.text.isEmpty ? null : rejectionReasonController.text);
            },
            child: const Text('Reject', style: TextStyle(color: Colors.red)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _updateReferralLoanStatus(loan, 'approved');
            },
            child: const Text('Approve', style: TextStyle(color: Colors.green)),
          ),
        ],
      ),
    );
  }
}
















