import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'nbfc_loans_list_screen.dart';
import '../../routes.dart';
import '../../data/supabase_service.dart';
import '../../app_state.dart';
import '../auth/local_signup.dart';

class NbfcHomeScreen extends StatefulWidget {
  const NbfcHomeScreen({super.key});

  @override
  State<NbfcHomeScreen> createState() => _NbfcHomeScreenState();
}

class _NbfcHomeScreenState extends State<NbfcHomeScreen> {
  final SupabaseService _supabaseService = SupabaseService();
  bool _isLoading = true;
  
  // Real data from Supabase
  int _totalApplications = 0;
  double _approvedAmount = 0.0;
  int _pendingReviews = 0;
  int _approvedToday = 0;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // Fetch all loan applications
      final applications = await _supabaseService.getAllLoanApplications();
      
      // Calculate statistics
      _totalApplications = applications.length;
      
      // Calculate approved amount
      _approvedAmount = applications
          .where((app) => app['status'] == 'Approved')
          .fold<double>(0.0, (sum, app) => sum + (app['loan_amount'] as num).toDouble());
      
      // Calculate pending reviews
      _pendingReviews = applications
          .where((app) => app['status'] == 'Pending')
          .length;
      
      // Calculate approved today
      final today = DateTime.now();
      _approvedToday = applications
          .where((app) {
            if (app['status'] != 'Approved') return false;
            final approvedDate = DateTime.tryParse(app['approved_at'] ?? '');
            return approvedDate != null && 
                   approvedDate.year == today.year &&
                   approvedDate.month == today.month &&
                   approvedDate.day == today.day;
          })
          .length;

      setState(() {
        _isLoading = false;
      });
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

  void _showSettingsDialog() {
    final appState = context.read<AppState>();
    final currentUser = appState.currentUser;
    
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          title: const Text(
            'Admin Settings',
            style: TextStyle(color: const Color(0xFFFFFFFF), fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Admin Details',
                  style: TextStyle(
                    color: const Color(0xFFFFFFFF),
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                _buildDetailRow('Name', currentUser?.name ?? 'N/A'),
                _buildDetailRow('Email', currentUser?.email ?? 'N/A'),
                _buildDetailRow('Role', 'NBFC Admin'),
                _buildDetailRow('Admin ID', currentUser?.id ?? 'N/A'),
                const SizedBox(height: 24),
                const Divider(color: Colors.grey),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _showLogoutConfirmation(),
                    icon: const Icon(Icons.logout, color: const Color(0xFFFFFFFF)),
                    label: const Text(
                      'Logout',
                      style: TextStyle(color: const Color(0xFFFFFFFF)),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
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
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'Close',
                style: TextStyle(color: Colors.grey),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: const Color(0xFFFFFFFF),
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showLogoutConfirmation() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          title: const Text(
            'Confirm Logout',
            style: TextStyle(color: const Color(0xFFFFFFFF), fontWeight: FontWeight.bold),
          ),
          content: Text(
            'Are you sure you want to logout?', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'Cancel',
                style: TextStyle(color: Colors.grey),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.of(context).pop(); // Close confirmation dialog
                Navigator.of(context).pop(); // Close settings dialog
                await _logout();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: const Color(0xFFFFFFFF),
              ),
              child: const Text('Logout'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _logout() async {
    try {
      // Clear current user from AppState and session data
      final appState = context.read<AppState>();
      await appState.logout();
      
      if (mounted) {
        // Navigate to login screen
        Navigator.pushNamedAndRemoveUntil(
          context,
          Routes.login,
          (route) => false,
        );
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Logged out successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Logout error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F1724),
      body: SafeArea(
        child: Column(
          children: [
            // Header with superadmin theme
            Container(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'NBFC Admin Dashboard',
                          style: TextStyle(
                            color: const Color(0xFFFFFFFF),
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Manage loan applications and approvals',
                          style: TextStyle(
                            color: Color(0xFFFFFFFF).withOpacity(0.7),
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => _showSettingsDialog(),
                    icon: Icon(Icons.settings_outlined, color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  ),
                ],
              ),
            ),

            // Main Content
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Welcome Section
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
                              'Welcome back, Admin User',
                              style: TextStyle(
                                color: const Color(0xFFFFFFFF),
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Manage loan applications and track performance',
                              style: TextStyle(
                                color: Color(0xFFFFFFFF).withOpacity(0.7),
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Summary Statistics Cards
                      if (_isLoading)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(40),
                            child: CircularProgressIndicator(),
                          ),
                        )
                      else ...[
                        Row(
                          children: [
                            Expanded(
                              child: _buildStatCard(
                                _totalApplications.toString(),
                                'Total Applications',
                                Icons.people_outline,
                                Colors.cyanAccent,
                                () {
                                  Navigator.pushNamed(context, Routes.allApplications);
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildStatCard(
                                '\$${(_approvedAmount / 1000000).toStringAsFixed(1)}M',
                                'Approved Amount',
                                Icons.attach_money,
                                Colors.green,
                                () {},
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _buildStatCard(
                                _pendingReviews.toString(),
                                'Pending Reviews',
                                Icons.pending_actions,
                                Colors.orange,
                                () {},
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildStatCard(
                                _approvedToday.toString(),
                                'Approved Today',
                                Icons.check_circle,
                                Colors.blue,
                                () {},
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 24),

                      // Quick Actions
                      const Text(
                        'Quick Actions',
                        style: TextStyle(
                          color: const Color(0xFFFFFFFF),
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _buildActionCard(
                              'Review Applications',
                              Icons.assignment,
                              Colors.cyanAccent,
                              () {
                                Navigator.pushNamed(context, Routes.allApplications);
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildActionCard(
                              'Analytics',
                              Icons.analytics,
                              const Color(0xFFD4AF37),
                              () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => const AnalyticsScreen(),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _buildActionCard(
                              'Reports',
                              Icons.assessment,
                              Colors.orange,
                              () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => const ReportsScreen(),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildActionCard(
                              'Settings',
                              Icons.settings,
                              Colors.grey,
                              () {
                                _showSettingsDialog();
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(String value, String label, IconData icon, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF12202B),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              spreadRadius: 1,
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 24),
                const Spacer(),
                Icon(Icons.arrow_forward_ios, color: Color(0xFFFFFFFF).withOpacity(0.54), size: 16),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              value,
              style: const TextStyle(
                color: const Color(0xFFFFFFFF),
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: Color(0xFFFFFFFF).withOpacity(0.7),
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCard(String title, IconData icon, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF12202B),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              spreadRadius: 1,
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(
                color: const Color(0xFFFFFFFF),
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

}

// Analytics Screen with Graphs
class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  final SupabaseService _supabaseService = SupabaseService();
  bool _isLoading = true;
  List<Map<String, dynamic>> _applications = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final applications = await _supabaseService.getAllLoanApplications();
      
      // If no data from Supabase, add some sample data for demonstration
      if (applications.isEmpty) {
        _applications = [
          {
            'id': '1',
            'status': 'Approved',
            'loan_amount': 250000,
            'created_at': DateTime.now().subtract(const Duration(days: 5)).toIso8601String(),
            'approved_at': DateTime.now().subtract(const Duration(days: 2)).toIso8601String(),
          },
          {
            'id': '2',
            'status': 'Pending',
            'loan_amount': 150000,
            'created_at': DateTime.now().subtract(const Duration(days: 3)).toIso8601String(),
          },
          {
            'id': '3',
            'status': 'Rejected',
            'loan_amount': 300000,
            'created_at': DateTime.now().subtract(const Duration(days: 7)).toIso8601String(),
          },
          {
            'id': '4',
            'status': 'Approved',
            'loan_amount': 500000,
            'created_at': DateTime.now().subtract(const Duration(days: 10)).toIso8601String(),
            'approved_at': DateTime.now().subtract(const Duration(days: 8)).toIso8601String(),
          },
          {
            'id': '5',
            'status': 'Approved',
            'loan_amount': 75000,
            'created_at': DateTime.now().subtract(const Duration(days: 1)).toIso8601String(),
            'approved_at': DateTime.now().toIso8601String(),
          },
        ];
      } else {
        _applications = applications;
      }
      
      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      // If error, still show sample data
      _applications = [
        {
          'id': '1',
          'status': 'Approved',
          'loan_amount': 250000,
          'created_at': DateTime.now().subtract(const Duration(days: 5)).toIso8601String(),
          'approved_at': DateTime.now().subtract(const Duration(days: 2)).toIso8601String(),
        },
        {
          'id': '2',
          'status': 'Pending',
          'loan_amount': 150000,
          'created_at': DateTime.now().subtract(const Duration(days: 3)).toIso8601String(),
        },
        {
          'id': '3',
          'status': 'Rejected',
          'loan_amount': 300000,
          'created_at': DateTime.now().subtract(const Duration(days: 7)).toIso8601String(),
        },
      ];
      
      setState(() {
        _isLoading = false;
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Using sample data for demonstration. Error: $e'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F1724),
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back, color: const Color(0xFFFFFFFF)),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Analytics Dashboard',
                          style: TextStyle(
                            color: const Color(0xFFFFFFFF),
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Loan application insights and trends',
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
            ),

            // Content
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Status Distribution Chart
                          _buildStatusChart(),
                          const SizedBox(height: 24),
                          
                          // Monthly Trends Chart
                          _buildMonthlyTrendsChart(),
                          const SizedBox(height: 24),
                          
                          // Loan Amount Distribution
                          _buildLoanAmountChart(),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusChart() {
    final statusCounts = <String, int>{};
    for (final app in _applications) {
      final status = app['status'] ?? 'Unknown';
      statusCounts[status] = (statusCounts[status] ?? 0) + 1;
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF12202B),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Application Status Distribution',
            style: TextStyle(
              color: const Color(0xFFFFFFFF),
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),
          ...statusCounts.entries.map((entry) {
            final percentage = _applications.isEmpty 
                ? 0.0 
                : (entry.value / _applications.length) * 100;
            
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: _getStatusColor(entry.key),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      entry.key,
                      style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                    ),
                  ),
                  Text(
                    '${entry.value} (${percentage.toStringAsFixed(1)}%)',
                    style: const TextStyle(color: const Color(0xFFFFFFFF)),
                  ),
                ],
              ),
            );
          }).toList(),
        ],
      ),
    );
  }

  Widget _buildMonthlyTrendsChart() {
    // Group applications by month
    final monthlyData = <String, int>{};
    for (final app in _applications) {
      final date = DateTime.tryParse(app['created_at'] ?? '');
      if (date != null) {
        final monthKey = '${date.year}-${date.month.toString().padLeft(2, '0')}';
        monthlyData[monthKey] = (monthlyData[monthKey] ?? 0) + 1;
      }
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF12202B),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Monthly Application Trends',
            style: TextStyle(
              color: const Color(0xFFFFFFFF),
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),
          ...monthlyData.entries.map((entry) {
            final maxCount = monthlyData.values.isEmpty ? 1 : monthlyData.values.reduce((a, b) => a > b ? a : b);
            final barWidth = (entry.value / maxCount) * 200;
            
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Flexible(
                    flex: 2,
                    child: Text(
                      entry.key,
                      style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7), fontSize: 12),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    flex: 3,
                    child: Container(
                      width: barWidth,
                      height: 20,
                      decoration: BoxDecoration(
                        color: Colors.cyanAccent,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    flex: 1,
                    child: Text(
                      entry.value.toString(),
                      style: const TextStyle(color: const Color(0xFFFFFFFF), fontSize: 11),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ],
      ),
    );
  }

  Widget _buildLoanAmountChart() {
    final amountRanges = <String, int>{
      '0-50K': 0,
      '50K-100K': 0,
      '100K-500K': 0,
      '500K-1M': 0,
      '1M+': 0,
    };

    for (final app in _applications) {
      final amount = (app['loan_amount'] as num?)?.toDouble() ?? 0;
      if (amount <= 50000) {
        amountRanges['0-50K'] = amountRanges['0-50K']! + 1;
      } else if (amount <= 100000) {
        amountRanges['50K-100K'] = amountRanges['50K-100K']! + 1;
      } else if (amount <= 500000) {
        amountRanges['100K-500K'] = amountRanges['100K-500K']! + 1;
      } else if (amount <= 1000000) {
        amountRanges['500K-1M'] = amountRanges['500K-1M']! + 1;
      } else {
        amountRanges['1M+'] = amountRanges['1M+']! + 1;
      }
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF12202B),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Loan Amount Distribution',
            style: TextStyle(
              color: const Color(0xFFFFFFFF),
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),
          ...amountRanges.entries.map((entry) {
            final percentage = _applications.isEmpty 
                ? 0.0 
                : (entry.value / _applications.length) * 100;
            
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 80,
                    child: Text(
                      entry.key,
                      style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7), fontSize: 12),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: LinearProgressIndicator(
                      value: _applications.isEmpty ? 0.0 : entry.value / _applications.length,
                      backgroundColor: Colors.grey[800],
                      valueColor: const AlwaysStoppedAnimation<Color>(Colors.cyanAccent),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '${entry.value} (${percentage.toStringAsFixed(1)}%)',
                    style: const TextStyle(color: const Color(0xFFFFFFFF)),
                  ),
                ],
              ),
            );
          }).toList(),
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
        return Colors.green;
      case 'pending':
        return Colors.orange;
      case 'rejected':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}

// Reports Screen
class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F1724),
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back, color: const Color(0xFFFFFFFF)),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Reports',
                          style: TextStyle(
                            color: const Color(0xFFFFFFFF),
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Generate and download reports',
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
            ),

            // Content
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    _buildReportCard(
                      'Application Summary Report',
                      'Generate a comprehensive report of all loan applications',
                      Icons.description,
                      () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const ApplicationSummaryReport(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    _buildReportCard(
                      'Monthly Performance Report',
                      'View monthly statistics and performance metrics',
                      Icons.trending_up,
                      () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const MonthlyPerformanceReport(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    _buildReportCard(
                      'Approval Rate Analysis',
                      'Analyze approval rates and rejection reasons',
                      Icons.analytics,
                      () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const ApprovalRateAnalysis(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReportCard(String title, String description, IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF12202B),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              spreadRadius: 1,
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(icon, color: Colors.cyanAccent, size: 32),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: const Color(0xFFFFFFFF),
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: TextStyle(
                      color: Color(0xFFFFFFFF).withOpacity(0.7),
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios, color: Color(0xFFFFFFFF).withOpacity(0.54), size: 16),
          ],
        ),
      ),
    );
  }
}

// Application Summary Report
class ApplicationSummaryReport extends StatefulWidget {
  const ApplicationSummaryReport({super.key});

  @override
  State<ApplicationSummaryReport> createState() => _ApplicationSummaryReportState();
}

class _ApplicationSummaryReportState extends State<ApplicationSummaryReport> {
  final SupabaseService _supabaseService = SupabaseService();
  bool _isLoading = true;
  List<Map<String, dynamic>> _applications = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final applications = await _supabaseService.getAllLoanApplications();
      setState(() {
        _applications = applications;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F1724),
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back, color: const Color(0xFFFFFFFF)),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Application Summary Report',
                          style: TextStyle(
                            color: const Color(0xFFFFFFFF),
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Comprehensive overview of all loan applications',
                          style: TextStyle(
                            color: Color(0xFFFFFFFF).withOpacity(0.7),
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Export feature coming soon!'),
                          backgroundColor: Colors.orange,
                        ),
                      );
                    },
                    icon: Icon(Icons.download, color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  ),
                ],
              ),
            ),

            // Content
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Summary Cards
                          Row(
                            children: [
                              Expanded(
                                child: _buildSummaryCard(
                                  'Total Applications',
                                  _applications.length.toString(),
                                  Icons.assignment,
                                  Colors.cyanAccent,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildSummaryCard(
                                  'Approved',
                                  _applications.where((app) => app['status'] == 'Approved').length.toString(),
                                  Icons.check_circle,
                                  Colors.green,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _buildSummaryCard(
                                  'Pending',
                                  _applications.where((app) => app['status'] == 'Pending').length.toString(),
                                  Icons.pending,
                                  Colors.orange,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildSummaryCard(
                                  'Rejected',
                                  _applications.where((app) => app['status'] == 'Rejected').length.toString(),
                                  Icons.cancel,
                                  Colors.red,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),

                          // Applications List
                          const Text(
                            'All Applications',
                            style: TextStyle(
                              color: const Color(0xFFFFFFFF),
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ..._applications.map((app) => _buildApplicationCard(app)).toList(),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF12202B),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 32),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              color: const Color(0xFFFFFFFF),
              fontSize: 24,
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

  Widget _buildApplicationCard(Map<String, dynamic> app) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF12202B),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Application #${app['id']}',
                  style: const TextStyle(
                    color: const Color(0xFFFFFFFF),
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Amount: \$${((app['loan_amount'] as num?)?.toDouble() ?? 0).toStringAsFixed(0)}',
                  style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                ),
                Text(
                  'Status: ${app['status'] ?? 'Unknown'}',
                  style: TextStyle(
                    color: _getStatusColor(app['status'] ?? ''),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
        return Colors.green;
      case 'pending':
        return Colors.orange;
      case 'rejected':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}

// Monthly Performance Report
class MonthlyPerformanceReport extends StatefulWidget {
  const MonthlyPerformanceReport({super.key});

  @override
  State<MonthlyPerformanceReport> createState() => _MonthlyPerformanceReportState();
}

class _MonthlyPerformanceReportState extends State<MonthlyPerformanceReport> {
  final SupabaseService _supabaseService = SupabaseService();
  bool _isLoading = true;
  List<Map<String, dynamic>> _applications = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final applications = await _supabaseService.getAllLoanApplications();
      setState(() {
        _applications = applications;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F1724),
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back, color: const Color(0xFFFFFFFF)),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Monthly Performance Report',
                          style: TextStyle(
                            color: const Color(0xFFFFFFFF),
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Monthly statistics and performance metrics',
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
            ),

            // Content
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Monthly Performance Chart
                          _buildMonthlyPerformanceChart(),
                          const SizedBox(height: 24),
                          
                          // Performance Metrics
                          _buildPerformanceMetrics(),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthlyPerformanceChart() {
    // Group applications by month
    final monthlyData = <String, Map<String, int>>{};
    for (final app in _applications) {
      final date = DateTime.tryParse(app['created_at'] ?? '');
      if (date != null) {
        final monthKey = '${date.year}-${date.month.toString().padLeft(2, '0')}';
        if (!monthlyData.containsKey(monthKey)) {
          monthlyData[monthKey] = {'total': 0, 'approved': 0, 'pending': 0, 'rejected': 0};
        }
        monthlyData[monthKey]!['total'] = monthlyData[monthKey]!['total']! + 1;
        monthlyData[monthKey]![app['status']?.toLowerCase() ?? 'pending'] = 
            (monthlyData[monthKey]![app['status']?.toLowerCase() ?? 'pending'] ?? 0) + 1;
      }
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF12202B),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Monthly Application Trends',
            style: TextStyle(
              color: const Color(0xFFFFFFFF),
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),
          ...monthlyData.entries.map((entry) {
            final data = entry.value;
            final total = data['total']!;
            final approved = data['approved']!;
            final pending = data['pending']!;
            final rejected = data['rejected']!;
            
            return Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF16202A),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.key,
                    style: const TextStyle(
                      color: const Color(0xFFFFFFFF),
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _buildMetricBar('Total', total, Colors.cyanAccent),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildMetricBar('Approved', approved, Colors.green),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _buildMetricBar('Pending', pending, Colors.orange),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildMetricBar('Rejected', rejected, Colors.red),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }).toList(),
        ],
      ),
    );
  }

  Widget _buildMetricBar(String label, int value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$label: $value',
          style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7), fontSize: 12),
        ),
        const SizedBox(height: 4),
        LinearProgressIndicator(
          value: value / 10, // Normalize for display
          backgroundColor: Colors.grey[800],
          valueColor: AlwaysStoppedAnimation<Color>(color),
        ),
      ],
    );
  }

  Widget _buildPerformanceMetrics() {
    final totalApplications = _applications.length;
    final approvedApplications = _applications.where((app) => app['status'] == 'Approved').length;
    final approvalRate = totalApplications > 0 ? (approvedApplications / totalApplications) * 100 : 0.0;
    
    final totalAmount = _applications.fold<double>(0.0, (sum, app) => 
        sum + ((app['loan_amount'] as num?)?.toDouble() ?? 0));
    final approvedAmount = _applications
        .where((app) => app['status'] == 'Approved')
        .fold<double>(0.0, (sum, app) => 
            sum + ((app['loan_amount'] as num?)?.toDouble() ?? 0));

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF12202B),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Performance Metrics',
            style: TextStyle(
              color: const Color(0xFFFFFFFF),
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _buildMetricCard(
                  'Approval Rate',
                  '${approvalRate.toStringAsFixed(1)}%',
                  Icons.trending_up,
                  Colors.green,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildMetricCard(
                  'Total Amount',
                  '\$${(totalAmount / 1000000).toStringAsFixed(1)}M',
                  Icons.attach_money,
                  Colors.cyanAccent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildMetricCard(
                  'Approved Amount',
                  '\$${(approvedAmount / 1000000).toStringAsFixed(1)}M',
                  Icons.check_circle,
                  Colors.blue,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildMetricCard(
                  'Avg. Loan Size',
                  '\$${totalApplications > 0 ? (totalAmount / totalApplications / 1000).toStringAsFixed(0) : 0}K',
                  Icons.analytics,
                  Colors.orange,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF16202A),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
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
}

// Approval Rate Analysis
class ApprovalRateAnalysis extends StatefulWidget {
  const ApprovalRateAnalysis({super.key});

  @override
  State<ApprovalRateAnalysis> createState() => _ApprovalRateAnalysisState();
}

class _ApprovalRateAnalysisState extends State<ApprovalRateAnalysis> {
  final SupabaseService _supabaseService = SupabaseService();
  bool _isLoading = true;
  List<Map<String, dynamic>> _applications = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final applications = await _supabaseService.getAllLoanApplications();
      setState(() {
        _applications = applications;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F1724),
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back, color: const Color(0xFFFFFFFF)),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Approval Rate Analysis',
                          style: TextStyle(
                            color: const Color(0xFFFFFFFF),
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Analyze approval rates and rejection reasons',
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
            ),

            // Content
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Approval Rate Chart
                          _buildApprovalRateChart(),
                          const SizedBox(height: 24),
                          
                          // Rejection Analysis
                          _buildRejectionAnalysis(),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildApprovalRateChart() {
    final totalApplications = _applications.length;
    final approvedApplications = _applications.where((app) => app['status'] == 'Approved').length;
    final pendingApplications = _applications.where((app) => app['status'] == 'Pending').length;
    final rejectedApplications = _applications.where((app) => app['status'] == 'Rejected').length;
    
    final approvalRate = totalApplications > 0 ? (approvedApplications / totalApplications) * 100 : 0.0;
    final pendingRate = totalApplications > 0 ? (pendingApplications / totalApplications) * 100 : 0.0;
    final rejectionRate = totalApplications > 0 ? (rejectedApplications / totalApplications) * 100 : 0.0;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF12202B),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Approval Rate Breakdown',
            style: TextStyle(
              color: const Color(0xFFFFFFFF),
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),
          
          // Approval Rate
          _buildRateBar('Approved', approvalRate, Colors.green, approvedApplications),
          const SizedBox(height: 12),
          
          // Pending Rate
          _buildRateBar('Pending', pendingRate, Colors.orange, pendingApplications),
          const SizedBox(height: 12),
          
          // Rejection Rate
          _buildRateBar('Rejected', rejectionRate, Colors.red, rejectedApplications),
          
          const SizedBox(height: 20),
          
          // Summary
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF16202A),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Total Applications:', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
                    Text('$totalApplications', style: const TextStyle(color: const Color(0xFFFFFFFF), fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Approval Rate:', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
                    Text('${approvalRate.toStringAsFixed(1)}%', style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Rejection Rate:', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
                    Text('${rejectionRate.toStringAsFixed(1)}%', style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRateBar(String label, double rate, Color color, int count) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
            Text('$count (${rate.toStringAsFixed(1)}%)', style: const TextStyle(color: const Color(0xFFFFFFFF))),
          ],
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: rate / 100,
          backgroundColor: Colors.grey[800],
          valueColor: AlwaysStoppedAnimation<Color>(color),
        ),
      ],
    );
  }

  Widget _buildRejectionAnalysis() {
    final rejectedApplications = _applications.where((app) => app['status'] == 'Rejected').toList();
    
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF12202B),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Rejection Analysis',
            style: TextStyle(
              color: const Color(0xFFFFFFFF),
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),
          
          if (rejectedApplications.isEmpty)
            Text(
              'No rejected applications to analyze.', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
            )
          else
            ...rejectedApplications.map((app) => Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF16202A),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Application #${app['id']}',
                    style: const TextStyle(
                      color: const Color(0xFFFFFFFF),
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Amount: \$${((app['loan_amount'] as num?)?.toDouble() ?? 0).toStringAsFixed(0)}',
                    style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  ),
                  Text(
                    'Rejected on: ${DateTime.tryParse(app['created_at'] ?? '')?.toString().split(' ')[0] ?? 'Unknown'}',
                    style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  ),
                ],
              ),
            )).toList(),
        ],
      ),
    );
  }
}