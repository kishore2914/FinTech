import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../data/supabase_service.dart';

class LoanApplicationTrackingScreen extends StatefulWidget {
  final Map<String, dynamic> application;

  const LoanApplicationTrackingScreen({
    super.key,
    required this.application,
  });

  @override
  State<LoanApplicationTrackingScreen> createState() => _LoanApplicationTrackingScreenState();
}

class _LoanApplicationTrackingScreenState extends State<LoanApplicationTrackingScreen> {
  late Map<String, dynamic> _application = widget.application;
  final SupabaseService _supabaseService = SupabaseService();
  bool _isLoading = false;
  
  @override
  void initState() {
    super.initState();
    _refreshApplicationData();
    // Auto-refresh every 5 seconds to get latest status
    _startAutoRefresh();
  }
  
  void _startAutoRefresh() {
    // Refresh every 5 seconds
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted) {
        _refreshApplicationData();
        _startAutoRefresh(); // Schedule next refresh
      }
    });
  }
  
  Future<void> _refreshApplicationData() async {
    if (_application['id'] == null) return;
    
    try {
      setState(() {
        _isLoading = true;
      });
      
      final applicationId = _application['id'].toString();
      final updatedApplication = await _supabaseService.getLoanApplicationById(applicationId);
      
      if (updatedApplication != null && mounted) {
        setState(() {
          _application = updatedApplication;
          _isLoading = false;
        });
      } else if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error refreshing application data: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }
  
  Map<String, dynamic> get application => _application;

  String _getDisplayStatus(String? status) {
    if (status == null) return 'Pending';
    final statusLower = status.toLowerCase();
    
    switch (statusLower) {
      case 'pending':
        return 'Pending';
      case 'accepted':
      case 'approved':
        return 'Accepted';
      case 'verified':
        return 'Verified';
      case 'loan disbursed':
      case 'loan_disbursed':
      case 'disbursed':
        return 'Loan Disbursed';
      case 'product delivered':
      case 'delivered':
      case 'completed':
        return 'Product Delivered';
      case 'rejected':
        return 'Rejected';
      case 'processing':
        return 'Processing';
      default:
        return status;
    }
  }

  List<Map<String, dynamic>> _getTrackingSteps() {
    final status = application['status'] ?? 'pending';
    final statusLower = status.toString().toLowerCase();
    final displayStatus = _getDisplayStatus(status);
    final applicationDate = application['created_at'];
    final isProductLoan = application['loan_type'] == 'product' || application['product_id'] != null;
    
    // Generate tracking steps based on application status
    final steps = <Map<String, dynamic>>[];
    
    // Step 1: Application Submitted (always shown)
    steps.add({
      'title': 'Application Submitted',
      'description': 'Your loan application has been submitted',
      'date': applicationDate,
      'completed': true,
      'icon': Icons.description,
      'color': Colors.blue,
    });
    
    // Step 2: Accepted (shown when status is accepted or higher)
    if (statusLower == 'accepted' || 
        statusLower == 'approved' ||
        statusLower == 'verified' ||
        statusLower == 'loan disbursed' ||
        statusLower == 'loan_disbursed' ||
        statusLower == 'disbursed' ||
        statusLower == 'delivered' ||
        statusLower == 'product delivered' ||
        statusLower == 'completed') {
      steps.add({
        'title': 'Accepted',
        'description': 'Your loan application has been accepted',
        'date': application['approved_at'] ?? application['accepted_at'] ?? (applicationDate != null ? _addDays(applicationDate, 1) : null),
        'completed': true,
        'icon': Icons.check_circle,
        'color': Colors.green,
      });
    } else if (statusLower != 'rejected') {
      // Show as pending if not rejected
      steps.add({
        'title': 'Accepted',
        'description': 'Waiting for application acceptance',
        'date': null,
        'completed': false,
        'icon': Icons.schedule,
        'color': Colors.orange,
      });
    }
    
    // Step 3: Verified (shown when status is verified or higher)
    if (statusLower == 'verified' ||
        statusLower == 'loan disbursed' ||
        statusLower == 'loan_disbursed' ||
        statusLower == 'disbursed' ||
        statusLower == 'delivered' ||
        statusLower == 'product delivered' ||
        statusLower == 'completed') {
      steps.add({
        'title': 'Verified',
        'description': 'Your application and documents have been verified',
        'date': application['verified_at'] ?? (applicationDate != null ? _addDays(applicationDate, 2) : null),
        'completed': true,
        'icon': Icons.verified,
        'color': Colors.green,
      });
    } else if (statusLower == 'accepted' || statusLower == 'approved') {
      // Show as pending if accepted but not yet verified
      steps.add({
        'title': 'Verified',
        'description': 'Waiting for verification',
        'date': null,
        'completed': false,
        'icon': Icons.verified_user,
        'color': Colors.orange,
      });
    }
    
    // Step 4: Loan Disbursed (shown when status is loan disbursed or higher)
    if (statusLower == 'loan disbursed' ||
        statusLower == 'loan_disbursed' ||
        statusLower == 'disbursed' ||
        statusLower == 'delivered' ||
        statusLower == 'product delivered' ||
        statusLower == 'completed') {
      steps.add({
        'title': 'Loan Disbursed',
        'description': 'Your loan amount has been disbursed',
        'date': application['disbursed_at'] ?? (applicationDate != null ? _addDays(applicationDate, 3) : null),
        'completed': true,
        'icon': Icons.account_balance_wallet,
        'color': Colors.green,
      });
    } else if (statusLower == 'verified') {
      // Show as pending if verified but not yet disbursed
      steps.add({
        'title': 'Loan Disbursed',
        'description': 'Waiting for loan disbursement',
        'date': null,
        'completed': false,
        'icon': Icons.account_balance_wallet_outlined,
        'color': Colors.orange,
      });
    }
    
    // Step 5: Product Delivered (only for product loans, shown when status is delivered/completed)
    if (isProductLoan) {
      if (statusLower == 'delivered' ||
          statusLower == 'product delivered' ||
          statusLower == 'completed') {
        steps.add({
          'title': 'Product Delivered',
          'description': 'Your product has been delivered',
          'date': application['delivered_at'] ?? application['completed_at'] ?? (applicationDate != null ? _addDays(applicationDate, 4) : null),
          'completed': true,
          'icon': Icons.local_shipping,
          'color': Colors.green,
        });
      } else if (statusLower == 'loan disbursed' ||
                 statusLower == 'loan_disbursed' ||
                 statusLower == 'disbursed') {
        // Show as pending if loan disbursed but product not yet delivered
        steps.add({
          'title': 'Product Delivered',
          'description': 'Waiting for product delivery',
          'date': null,
          'completed': false,
          'icon': Icons.local_shipping_outlined,
          'color': Colors.orange,
        });
      }
    }
    
    // Rejected (special case)
    if (displayStatus == 'Rejected') {
      // Replace all steps with rejection
      return [
        {
          'title': 'Application Submitted',
          'description': 'Your loan application has been submitted',
          'date': applicationDate,
          'completed': true,
          'icon': Icons.description,
          'color': Colors.blue,
        },
        {
          'title': 'Rejected',
          'description': application['rejection_reason'] ?? 'Your application has been rejected',
          'date': application['rejected_at'] ?? applicationDate,
          'completed': true,
          'icon': Icons.cancel,
          'color': Colors.red,
        },
      ];
    }
    
    return steps;
  }

  DateTime? _addDays(dynamic date, int days) {
    try {
      final dateStr = date.toString();
      final dateTime = DateTime.parse(dateStr);
      return dateTime.add(Duration(days: days));
    } catch (e) {
      return null;
    }
  }

  String _formatDate(dynamic date) {
    if (date == null) return 'N/A';
    try {
      final dateStr = date.toString();
      final dateTime = DateTime.parse(dateStr);
      return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
    } catch (e) {
      return 'N/A';
    }
  }

  String _formatNumber(dynamic number) {
    if (number == null) return '0';
    try {
      final num = double.parse(number.toString());
      final numStr = num.toStringAsFixed(0);
      
      // Indian numbering system: first 3 digits from right, then every 2 digits
      // Example: 300000 -> 3,00,000 | 1000000 -> 10,00,000 | 10000000 -> 1,00,00,000
      if (numStr.length <= 3) {
        return numStr;
      }
      
      // Reverse the string to work from right to left
      final reversed = numStr.split('').reversed.join();
      
      // Take first 3 digits (last 3 from original) - these don't get a comma
      final lastThree = reversed.substring(0, 3).split('').reversed.join();
      final remaining = reversed.substring(3);
      
      if (remaining.isEmpty) {
        return lastThree;
      }
      
      // Add comma every 2 digits for remaining part
      String formattedRemaining = '';
      for (int i = 0; i < remaining.length; i += 2) {
        if (i > 0) formattedRemaining += ',';
        final end = (i + 2 < remaining.length) ? i + 2 : remaining.length;
        formattedRemaining += remaining.substring(i, end);
      }
      
      // Reverse back to original order
      final cleanRemaining = formattedRemaining.split('').reversed.join();
      
      return '$cleanRemaining,$lastThree';
    } catch (e) {
      return number.toString();
    }
  }

  @override
  Widget build(BuildContext context) {
    final trackingSteps = _getTrackingSteps();
    final applicationId = application['id']?.toString() ?? 'N/A';
    final productName = application['product_name'] ?? 'Loan Application';
    final loanAmount = application['loan_amount'] ?? 0;
    final tenure = application['tenure_months'] ?? application['tenure'] ?? 0;
    final status = _getDisplayStatus(application['status']);
    
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF121212),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFFFFFFFF)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Track Application',
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: const Color(0xFFFFFFFF),
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _refreshApplicationData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_isLoading)
                  Container(
                    padding: const EdgeInsets.all(16),
                    child: Center(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Refreshing status...',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              color: const Color(0xFFBDBDBD),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              // Application Info Card
              Container(
                padding: const EdgeInsets.all(16),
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      productName,
                      style: GoogleFonts.inter(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFFFFFFFF),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(Icons.money, size: 16, color: const Color(0xFFBDBDBD)),
                        const SizedBox(width: 8),
                        Text(
                          'Amount: ₹${_formatNumber(loanAmount)}',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            color: const Color(0xFFBDBDBD),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.schedule, size: 16, color: const Color(0xFFBDBDBD)),
                        const SizedBox(width: 8),
                        Text(
                          'Tenure: $tenure months',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            color: const Color(0xFFBDBDBD),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.calendar_today, size: 16, color: const Color(0xFFBDBDBD)),
                        const SizedBox(width: 8),
                        Text(
                          'Applied: ${_formatDate(application['created_at'])}',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            color: const Color(0xFFBDBDBD),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: _getStatusColor(status).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _getStatusColor(status).withOpacity(0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _getStatusIcon(status),
                            size: 16,
                            color: _getStatusColor(status),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            status,
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: _getStatusColor(status),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Application Status',
                style: GoogleFonts.inter(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFFFFFFFF),
                ),
              ),
              const SizedBox(height: 16),
              // Tracking Steps
              ...trackingSteps.asMap().entries.map((entry) {
                final index = entry.key;
                final step = entry.value;
                final isLast = index == trackingSteps.length - 1;
                
                return _buildTrackingStep(
                  step: step,
                  isLast: isLast,
                  isCompleted: step['completed'] as bool,
                );
              }),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildTrackingStep({
    required Map<String, dynamic> step,
    required bool isLast,
    required bool isCompleted,
  }) {
    final title = step['title'] as String;
    final description = step['description'] as String;
    final date = step['date'];
    final icon = step['icon'] as IconData;
    final color = step['color'] as Color;
    
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Timeline indicator
        Column(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isCompleted ? color : const Color(0xFF2F2F2F),
                border: Border.all(
                  color: isCompleted ? color : const Color(0xFF2F2F2F),
                  width: 2,
                ),
              ),
              child: Icon(
                icon,
                color: isCompleted ? Colors.white : const Color(0xFFBDBDBD),
                size: 20,
              ),
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 60,
                color: isCompleted ? color : const Color(0xFF2F2F2F),
                margin: const EdgeInsets.symmetric(vertical: 4),
              ),
          ],
        ),
        const SizedBox(width: 16),
        // Step content
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: isCompleted ? const Color(0xFFFFFFFF) : const Color(0xFFBDBDBD),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: const Color(0xFFBDBDBD),
                  ),
                ),
                if (date != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    _formatDate(date),
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: const Color(0xFF888888),
                    ),
                  ),
                ],
                if (!isLast) const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Color _getStatusColor(String status) {
    final statusLower = status.toLowerCase();
    switch (statusLower) {
      case 'pending':
        return Colors.orange;
      case 'accepted':
      case 'approved':
        return Colors.green;
      case 'verified':
        return Colors.blue;
      case 'loan disbursed':
      case 'loan_disbursed':
      case 'disbursed':
        return Colors.green;
      case 'product delivered':
      case 'delivered':
      case 'completed':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      case 'processing':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  IconData _getStatusIcon(String status) {
    final statusLower = status.toLowerCase();
    switch (statusLower) {
      case 'pending':
        return Icons.schedule;
      case 'accepted':
      case 'approved':
        return Icons.check_circle;
      case 'verified':
        return Icons.verified;
      case 'loan disbursed':
      case 'loan_disbursed':
      case 'disbursed':
        return Icons.account_balance_wallet;
      case 'product delivered':
      case 'delivered':
      case 'completed':
        return Icons.local_shipping;
      case 'rejected':
        return Icons.cancel;
      case 'processing':
        return Icons.sync;
      default:
        return Icons.info;
    }
  }
}

