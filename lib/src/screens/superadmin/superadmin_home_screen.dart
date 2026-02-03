import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import 'dart:async';
import '../../app_state.dart';
import '../../routes.dart';
import '../auth/local_signup.dart';
import '../../services/email_service.dart';
import '../../services/notification_service.dart';
import '../../data/supabase_service.dart';

// SuperAdmin screen - Settings simplified to 3 fields only - V7.0
class SuperAdminHomeScreen extends StatefulWidget {
  const SuperAdminHomeScreen({super.key});
  @override
  State<SuperAdminHomeScreen> createState() => _SuperAdminHomeScreenState();
}

class _SuperAdminHomeScreenState extends State<SuperAdminHomeScreen> {
  final supabase = Supabase.instance.client;
  // UI state
  int _selectedIndex = 0; // 0 overview, 1 Admins, 2 Merchants, 3 Users
  bool _loading = true;
  String _searchQuery = '';
  String _statusFilter = 'all'; // all | active | inactive
  // Data
  List<Map<String, dynamic>> admins = [];
  List<Map<String, dynamic>> merchants = [];
  List<Map<String, dynamic>> users = [];
  // Controllers for Add form + search
  final TextEditingController _searchController = TextEditingController();
  final GlobalKey<FormState> _addFormKey = GlobalKey<FormState>();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchAllData();
    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text.trim();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchAllData() async {
    if (mounted) {
      setState(() => _loading = true);
    }
    try {
      // Get all users from database
      final allUsers = await supabase.from('users').select('*');
      
      // Filter users by role
      final adminUsers = allUsers.where((user) => user['role'] == 'nbfc_admin').toList();
      final merchantUsers = allUsers.where((user) => user['role'] == 'merchant').toList();
      final regularUsers = allUsers.where((user) => user['role'] == 'user').toList();
      
      if (mounted) {
        setState(() {
          admins = adminUsers;
          merchants = merchantUsers;
          users = regularUsers;
          _loading = false;
        });
      }
    } catch (e) {
      debugPrint('Error fetching data: $e');
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load data: $e')),
        );
      }
    }
  }

  Future<void> _toggleStatus(String table, String id, bool newValue) async {
    try {
      // Update user status in database
      await supabase.from('users').update({'is_active': newValue}).eq('id', id);
      
      // Optimistically update local state so UI reflects immediately
      setState(() {
        List<Map<String, dynamic>> target;
        if (table == 'admins') {
          target = admins;
        } else if (table == 'merchants') {
          target = merchants;
        } else {
          target = users;
        }
        final idx = target.indexWhere((u) => (u['id']?.toString() ?? '') == id);
        if (idx != -1) {
          final updated = Map<String, dynamic>.from(target[idx]);
          updated['is_active'] = newValue;
          target[idx] = updated;
        }
      });
      
      // Also refresh from server in background to stay consistent
      // but without flicker
      unawaited(_fetchAllData());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Status updated for user $id'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error updating status: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update status: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _deleteUserWithConfirm(String userId, String email) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0C1620),
        title: const Text('Delete User', style: TextStyle(color: const Color(0xFFFFFFFF))),
        content: Text('Are you sure you want to delete $email? This action cannot be undone.', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text('Cancel', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)))),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: const Color(0xFFFFFFFF)),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _deleteUser(userId);
    }
  }

  Future<void> _deleteUser(String userId) async {
    try {
      // Best-effort delete related rows; ignore failures
      try { await supabase.from('merchants').delete().eq('user_id', userId); } catch (_) {}
      try { await supabase.from('admins').delete().eq('user_id', userId); } catch (_) {}
      await supabase.from('users').delete().eq('id', userId);

      await _fetchAllData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('User deleted successfully'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete user: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _insertRecord(String table, String name, String email) async {
    try {
      // ensure table lowercase for safety
      table = table.toLowerCase();

      // Use a known temporary password for first login
      const String securePassword = 'TempPass123!';

      // Determine user role based on table
      String userRole = 'user'; // default
      if (table == 'merchants') {
        userRole = 'merchant';
      } else if (table == 'admins') {
        userRole = 'nbfc_admin';
      }

      // Check if a user with this email already exists
      String userId;
      final existingUser = await supabase
          .from('users')
          .select('id, role')
          .ilike('email', email)
          .maybeSingle();

      if (existingUser != null) {
        // Reuse existing user and ensure role matches intended role
        userId = (existingUser['id'] ?? '').toString();
        final existingRole = (existingUser['role'] ?? '').toString();
        if (existingRole != userRole && userRole.isNotEmpty) {
          await supabase.from('users').update({'role': userRole}).eq('id', userId);
        }
        // Note: Do not set is_first_login (column doesn't exist in users schema)
      } else {
        // Create user in database
        userId = const Uuid().v4();
        await supabase.from('users').insert({
          'id': userId,
          'email': email,
          'role': userRole,
          'full_name': name,
          'is_active': true,
          'created_at': DateTime.now().toIso8601String(),
        });
      }

      // If creating a merchant, also create merchant record
      if (table == 'merchants') {
        final supabaseService = SupabaseService();
        // Avoid duplicate merchant rows
        final existingMerchant = await supabase
            .from('merchants')
            .select('id')
            .eq('user_id', userId)
            .maybeSingle();
        if (existingMerchant == null) {
          await supabaseService.createMerchantRecord(userId, name, email);
        }
        
        // Send welcome notification to the new merchant
        await NotificationService.sendGeneralNotification(
          title: 'Welcome to SAANVIQ! 🎉',
          message: 'Your merchant account has been created successfully. You can now start adding products and managing your business on our platform.',
          data: {
            'type': 'merchant_account_created',
            'merchant_id': userId,
            'created_by': 'Super Admin',
          },
        );
      }
      
      // If creating an NBFC admin, skip inserting into admins table (schema differs across envs)
      if (table == 'admins') {
        // Send welcome notification to the new NBFC admin
        await NotificationService.sendGeneralNotification(
          title: 'Welcome to SAANVIQ Admin Panel! 🎉',
          message: 'Your NBFC admin account has been created successfully. You can now manage loan applications and oversee the platform operations.',
          data: {
            'type': 'nbfc_admin_account_created',
            'admin_id': userId,
            'created_by': 'Super Admin',
          },
        );
      }

      // Send credentials email; if it fails, show fallback dialog with credentials
      final emailSent = await _sendCredentialsEmail(email, name, securePassword, table);
      if (!emailSent && mounted) {
        await _showCredentialsDialog(name: name, email: email, password: securePassword);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$name added successfully! Login credentials sent to $email'),
            backgroundColor: Colors.green,
          ),
        );
      }

      // Refresh data
      await _fetchAllData();
    } catch (e) {
      debugPrint('Insert error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to add user: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  String _generateSecurePassword() {
    // Generate a secure password with letters, numbers, and special characters
    const String chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789!@#\$%^&*';
    final random = DateTime.now().millisecondsSinceEpoch;
    String password = '';
    
    for (int i = 0; i < 12; i++) {
      password += chars[random % chars.length];
    }
    
    return password;
  }

  Future<bool> _sendCredentialsEmail(String email, String name, String password, String role) async {
    try {
      bool emailSent = false;
      
      if (role == 'merchants') {
        // Send merchant-specific credentials email
        emailSent = await EmailService.sendMerchantCredentialsEmail(
          recipientEmail: email,
          recipientName: name,
          password: password,
          loginUrl: 'https://jewelfinance.app/login', // Replace with actual login URL
        );
      } else if (role == 'admins') {
        // Send NBFC admin-specific credentials email
        emailSent = await EmailService.sendNbfcAdminCredentialsEmail(
          recipientEmail: email,
          recipientName: name,
          password: password,
          loginUrl: 'https://jewelfinance.app/login', // Replace with actual login URL
        );
      } else {
        // Send general credentials email
        emailSent = await EmailService.sendCredentialsEmail(
          recipientEmail: email,
          recipientName: name,
          password: password,
          role: role,
        );
      }

      if (emailSent) {
        debugPrint('✅ Credentials email sent successfully to $email');
        return true;
      } else {
        debugPrint('❌ Failed to send credentials email to $email');
        // Don't fail the user creation if email fails
        return false;
      }
    } catch (e) {
      debugPrint('❌ Email sending error: $e');
      // Don't fail the user creation if email fails
      return false;
    }
  }

  Future<void> _showCredentialsDialog({required String name, required String email, required String password}) async {
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0C1620),
        title: const Text('Credentials', style: TextStyle(color: const Color(0xFFFFFFFF))),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Name: $name', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
            const SizedBox(height: 6),
            Text('Email: $email', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
            const SizedBox(height: 6),
            Text('Temporary Password: $password', style: const TextStyle(color: Colors.cyanAccent)),
            const SizedBox(height: 12),
            Text('Share these credentials securely with the user.', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.38), fontSize: 12)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Close', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
          ),
        ],
      ),
    );
  }

  Future<void> _fixProductImages() async {
    try {
      // Show loading dialog
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const AlertDialog(
          backgroundColor: Color(0xFF0C1620),
          content: Row(
            children: [
              CircularProgressIndicator(color: Colors.cyanAccent),
              SizedBox(width: 16),
              Text('Fixing product images...', style: TextStyle(color: const Color(0xFFFFFFFF))),
            ],
          ),
        ),
      );

      // Step 1: Force clear mock URLs immediately
      await SupabaseService().forceClearMockUrls();
      
      // Step 2: Add test products with real images
      await SupabaseService().addTestProductsWithImages();

      // Close loading dialog
      if (mounted) {
        Navigator.of(context).pop();
        
        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Product images fixed successfully! Mock URLs cleared and test products added.'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      // Close loading dialog
      if (mounted) {
        Navigator.of(context).pop();
        
        // Show error message
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error fixing product images: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // search + filter helper
  List<Map<String, dynamic>> _applySearchAndFilter(List<Map<String, dynamic>> list) {
    final q = _searchQuery.toLowerCase().trim();
    return list.where((row) {
      final name = (row['full_name'] ?? '').toString().toLowerCase();
      final email = (row['email'] ?? '').toString().toLowerCase();
      // use 'is_active' column matching database schema
      final isActive = (row['is_active'] ?? true) == true;
      final statusMatch = _statusFilter == 'all' ||
          (_statusFilter == 'active' && isActive) ||
          (_statusFilter == 'inactive' && !isActive);
      // Enhanced search - works with partial matches for both name and email
      final textMatch = q.isEmpty || 
          name.contains(q) || 
          email.contains(q) ||
          name.split(' ').any((word) => word.startsWith(q)) ||
          email.split('@')[0].contains(q);
      return statusMatch && textMatch;
    }).toList();
  }

  // analytics helpers
  int _countActive(List<Map<String, dynamic>> list) =>
      list.where((r) => (r['is_active'] ?? true) == true).length;
  int _countInactive(List<Map<String, dynamic>> list) =>
      list.where((r) => (r['is_active'] ?? true) == false).length;

  // UI builders
  @override
  Widget build(BuildContext context) {
    // Clean build method - no debug prints
    return Scaffold(
      backgroundColor: const Color(0xFF0F1724),
      body: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 768) {
            return _buildMobileLayout();
          } else {
            return _buildDesktopLayout();
          }
        },
      ),
    );
  }

  Widget _buildMobileLayout() {
    return Column(
        children: [
        // Mobile header - ultra responsive for all screen sizes
        Container(
          padding: const EdgeInsets.all(8),
          color: const Color(0xFF0B1220),
          child: Column(
            children: [
              // Title row - no add button for overview
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Super Admin Console',
                      style: const TextStyle(
                        color: const Color(0xFFFFFFFF),
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  // Only show add button for Admins (1) and Merchants (2) tabs - NOT Overview (0) or Users (3)
                  if (_selectedIndex == 1 || _selectedIndex == 2) ...[
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 28,
                      child: ElevatedButton(
                        onPressed: () => _showAddDialog(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.cyanAccent,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          minimumSize: const Size(60, 28),
                        ),
                        child: const Text('Add', style: TextStyle(fontSize: 10)),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              // Search field - full width with proper constraints
              SizedBox(
                width: double.infinity,
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search by name or email',
                    filled: true,
                    fillColor: const Color(0xFF16202A),
                    prefixIcon: Icon(Icons.search, color: Color(0xFFFFFFFF).withOpacity(0.7), size: 16),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    isDense: true,
                  ),
                  style: const TextStyle(color: const Color(0xFFFFFFFF), fontSize: 12),
                ),
              ),
              const SizedBox(height: 8),
              // Filter and actions - ultra responsive layout
              LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth < 300) {
                    // Very small screens: stack everything vertically
                    return Column(
                      children: [
                        // Status filter - full width
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF16202A),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: DropdownButton<String>(
                            value: _statusFilter,
                            dropdownColor: const Color(0xFF0B1220),
                            underline: const SizedBox(),
                            isExpanded: true,
                            style: const TextStyle(color: const Color(0xFFFFFFFF), fontSize: 12),
                            items: const [
                              DropdownMenuItem(value: 'all', child: Text('All')),
                              DropdownMenuItem(value: 'active', child: Text('Active')),
                              DropdownMenuItem(value: 'inactive', child: Text('Inactive')),
                            ],
                            onChanged: (v) => setState(() => _statusFilter = v ?? 'all'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        // Action buttons - horizontal with proper spacing
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _buildMobileActionButton(
                              Icons.settings,
                              'Settings',
                              () => _showSettingsDialog(),
                              Colors.white70,
                            ),
                            _buildMobileActionButton(
                              Icons.logout,
                              'Logout',
                              () => _logout(),
                              Colors.redAccent,
                            ),
                          ],
                        ),
                      ],
                    );
                  } else {
                    // Larger mobile screens: horizontal layout
                    return Row(
                      children: [
                        // Status filter - flexible
                        Expanded(
                          flex: 2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF16202A),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: DropdownButton<String>(
                              value: _statusFilter,
                              dropdownColor: const Color(0xFF0B1220),
                              underline: const SizedBox(),
                              isExpanded: true,
                              style: const TextStyle(color: const Color(0xFFFFFFFF), fontSize: 12),
                              items: const [
                                DropdownMenuItem(value: 'all', child: Text('All')),
                                DropdownMenuItem(value: 'active', child: Text('Active')),
                                DropdownMenuItem(value: 'inactive', child: Text('Inactive')),
                              ],
                              onChanged: (v) => setState(() => _statusFilter = v ?? 'all'),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Action buttons - flexible
                        Expanded(
                          flex: 3,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              _buildMobileActionButton(
                                Icons.settings,
                                'Settings',
                                () => _showSettingsDialog(),
                                Colors.white70,
                              ),
                              _buildMobileActionButton(
                                Icons.logout,
                                'Logout',
                                () => _logout(),
                                Colors.redAccent,
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }
                },
              ),
            ],
          ),
        ),
        // Mobile content
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _buildSelectedScreen(),
        ),
        // Mobile bottom navigation
        Container(
          color: const Color(0xFF0B1220),
          child: SafeArea(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildMobileNavItem(Icons.grid_view, 'Overview', 0),
                _buildMobileNavItem(Icons.security, 'Admins', 1),
                _buildMobileNavItem(Icons.storefront, 'Merchants', 2),
                _buildMobileNavItem(Icons.group, 'Users', 3),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMobileActionButton(IconData icon, String label, VoidCallback onPressed, Color color) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 14),
            const SizedBox(height: 1),
            Text(
              label,
              style: TextStyle(color: color, fontSize: 8),
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopLayout() {
    return Row(
      children: [
        // Desktop sidebar
          NavigationRail(
            backgroundColor: const Color(0xFF0B1220),
            selectedIndex: _selectedIndex,
            onDestinationSelected: (i) => setState(() => _selectedIndex = i),
            labelType: NavigationRailLabelType.all,
            selectedIconTheme: IconThemeData(color: Colors.cyanAccent),
            unselectedIconTheme: IconThemeData(color: Color(0xFFFFFFFF).withOpacity(0.54)),
            destinations: const [
              NavigationRailDestination(icon: Icon(Icons.grid_view), label: Text('Overview')),
              NavigationRailDestination(icon: Icon(Icons.security), label: Text('Admins')),
              NavigationRailDestination(icon: Icon(Icons.storefront), label: Text('Merchants')),
              NavigationRailDestination(icon: Icon(Icons.group), label: Text('Users')),
            ],
          ),
        // Desktop main area
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                      _buildDesktopHeader(),
                        const SizedBox(height: 16),
                        Expanded(child: _buildSelectedScreen()),
                      ],
                    ),
            ),
          )
        ],
    );
  }

  Widget _buildMobileNavItem(IconData icon, String label, int index) {
    final isSelected = _selectedIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedIndex = index),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: isSelected ? Colors.cyanAccent : Colors.white54,
              size: 20,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.cyanAccent : Colors.white54,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopHeader() {
    return Column(
      children: [
        // Title row
        Row(
          children: [
            Text(
              'Super Admin Console',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: const Color(0xFFFFFFFF),
                fontSize: 22,
              ),
            ),
            const Spacer(),
            // Only show add button for Admins (1) and Merchants (2) tabs - NOT Overview (0) or Users (3)
            if (_selectedIndex == 1 || _selectedIndex == 2)
            ElevatedButton.icon(
              onPressed: () => _showAddDialog(),
              icon: const Icon(Icons.add),
              label: const Text('Add New'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.cyanAccent,
                  foregroundColor: Colors.black,
                ),
            ),
            const SizedBox(width: 8),
            // Fix Product Images button
            ElevatedButton.icon(
              onPressed: () => _fixProductImages(),
              icon: const Icon(Icons.image),
              label: const Text('Fix Images'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: const Color(0xFFFFFFFF),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        // Search and filter row
        Row(
          children: [
            Expanded(
              flex: 3,
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search by name or email',
                  filled: true,
                  fillColor: const Color(0xFF16202A),
                  prefixIcon: Icon(Icons.search, color: Color(0xFFFFFFFF).withOpacity(0.7)),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide.none,
                  ),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
              ),
            ),
            const SizedBox(width: 12),
            // Status filter
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF16202A),
                borderRadius: BorderRadius.circular(8),
              ),
              child: DropdownButton<String>(
                value: _statusFilter,
                dropdownColor: const Color(0xFF0B1220),
                underline: const SizedBox(),
                items: const [
                  DropdownMenuItem(value: 'all', child: Text('All', style: TextStyle(color: const Color(0xFFFFFFFF)))),
                  DropdownMenuItem(value: 'active', child: Text('Active', style: TextStyle(color: const Color(0xFFFFFFFF)))),
                  DropdownMenuItem(value: 'inactive', child: Text('Inactive', style: TextStyle(color: const Color(0xFFFFFFFF)))),
                ],
                onChanged: (v) => setState(() => _statusFilter = v ?? 'all'),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
              ),
            ),
            const SizedBox(width: 12),
            // Action buttons
            IconButton(
              onPressed: () => _showSettingsDialog(),
              icon: Icon(Icons.settings, color: Color(0xFFFFFFFF).withOpacity(0.7)),
              tooltip: 'Settings',
            ),
            IconButton(
              onPressed: () => _logout(),
              icon: const Icon(Icons.logout, color: Colors.redAccent),
              tooltip: 'Logout',
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSelectedScreen() {
    switch (_selectedIndex) {
      case 0:
        return _buildOverview();
      case 1:
        return _buildTableScreen('admins', admins);
      case 2:
        return _buildTableScreen('merchants', merchants);
      case 3:
        return _buildTableScreen('users', users);
      default:
        return _buildOverview();
    }
  }

  Widget _buildOverview() {
    final totalAdmins = admins.length;
    final totalMerchants = merchants.length;
    final totalUsers = users.length;
    final activeAdmins = _countActive(admins);
    final activeMerchants = _countActive(merchants);
    final activeUsers = _countActive(users);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Summary cards - responsive
          _buildSummaryCards(totalUsers, totalMerchants, totalAdmins, activeUsers, activeMerchants, activeAdmins),
          const SizedBox(height: 20),
          // Charts - responsive
          _buildCharts(totalUsers, totalMerchants, totalAdmins, activeUsers, activeMerchants, activeAdmins),
          const SizedBox(height: 20),
          // Info cards - responsive
          _buildInfoCards(totalUsers, totalMerchants, totalAdmins),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildSummaryCards(int totalUsers, int totalMerchants, int totalAdmins, int activeUsers, int activeMerchants, int activeAdmins) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 600) {
          // Mobile: stack vertically
          return Column(
            children: [
              _buildSummaryCard('Users', totalUsers, activeUsers),
              const SizedBox(height: 8),
              _buildSummaryCard('Merchants', totalMerchants, activeMerchants),
              const SizedBox(height: 8),
              _buildSummaryCard('Admins', totalAdmins, activeAdmins),
            ],
          );
        } else {
          // Desktop: horizontal layout
          return Row(
            children: [
              Expanded(child: _buildSummaryCard('Users', totalUsers, activeUsers)),
              const SizedBox(width: 8),
              Expanded(child: _buildSummaryCard('Merchants', totalMerchants, activeMerchants)),
              const SizedBox(width: 8),
              Expanded(child: _buildSummaryCard('Admins', totalAdmins, activeAdmins)),
            ],
          );
        }
      },
    );
  }

  Widget _buildSummaryCard(String title, int total, int active) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF12202B),
        borderRadius: BorderRadius.circular(12),
      ),
        child: Row(
          children: [
          CircleAvatar(
            backgroundColor: Colors.cyanAccent,
            radius: 20,
            child: Text(
              title[0],
              style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
            ),
          ),
            const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7), fontSize: 14),
                ),
                const SizedBox(height: 4),
                Text(
                  '$total total',
                  style: const TextStyle(color: const Color(0xFFFFFFFF), fontWeight: FontWeight.bold, fontSize: 16),
                ),
                Text(
                  '$active active',
                  style: const TextStyle(color: Colors.greenAccent, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCharts(int totalUsers, int totalMerchants, int totalAdmins, int activeUsers, int activeMerchants, int activeAdmins) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 800) {
          // Mobile: stack vertically
          return Column(
        children: [
              _buildUserDistributionPieChart(totalUsers, totalMerchants, totalAdmins),
              const SizedBox(height: 16),
              _buildActiveBarChart(activeAdmins, activeMerchants, activeUsers),
            ],
          );
        } else {
          // Desktop: side by side
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _buildUserDistributionPieChart(totalUsers, totalMerchants, totalAdmins)),
              const SizedBox(width: 16),
              Expanded(child: _buildActiveBarChart(activeAdmins, activeMerchants, activeUsers)),
            ],
          );
        }
      },
    );
  }

  Widget _buildUserDistributionPieChart(int users, int merchants, int admins) {
    final total = (users + merchants + admins).toDouble();
    final usersVal = total == 0 ? 0.1 : (users / total) * 100;
    final merchantsVal = total == 0 ? 0.1 : (merchants / total) * 100;
    final adminsVal = total == 0 ? 0.1 : (admins / total) * 100;
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF12202B),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          const Text(
            'User Distribution',
            style: TextStyle(color: const Color(0xFFFFFFFF), fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 200,
            child: PieChart(
              PieChartData(
                sections: [
                  PieChartSectionData(
                    value: usersVal,
                    title: '${usersVal.toStringAsFixed(0)}%',
                    color: Colors.blue,
                  ),
                  PieChartSectionData(
                    value: merchantsVal,
                    title: '${merchantsVal.toStringAsFixed(0)}%',
                    color: Colors.orange,
                  ),
                  PieChartSectionData(
                    value: adminsVal,
                    title: '${adminsVal.toStringAsFixed(0)}%',
                    color: const Color(0xFFD4AF37),
                  ),
                ],
                centerSpaceRadius: 30,
                sectionsSpace: 4,
              ),
            ),
          ),
          const SizedBox(height: 16),
          _buildLegend(users, merchants, admins),
        ],
      ),
    );
  }

  Widget _buildLegend(int users, int merchants, int admins) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 400) {
          // Very small screens: stack vertically
          return Column(
            children: [
              _buildLegendItem(Colors.blue, 'Users ($users)'),
              const SizedBox(height: 8),
              _buildLegendItem(Colors.orange, 'Merchants ($merchants)'),
              const SizedBox(height: 8),
              _buildLegendItem(const Color(0xFFD4AF37), 'Admins ($admins)'),
            ],
          );
        } else {
          // Larger screens: horizontal
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildLegendItem(Colors.blue, 'Users ($users)'),
              _buildLegendItem(Colors.orange, 'Merchants ($merchants)'),
              _buildLegendItem(const Color(0xFFD4AF37), 'Admins ($admins)'),
            ],
          );
        }
      },
    );
  }

  Widget _buildLegendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(6),
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7), fontSize: 12),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildActiveBarChart(int aAdmins, int aMerchants, int aUsers) {
    final max = [aAdmins, aMerchants, aUsers].fold<int>(1, (p, n) => n > p ? n : p);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF12202B),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          const Text(
            'Active Counts',
            style: TextStyle(color: const Color(0xFFFFFFFF), fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 200,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: (max <= 0 ? 1 : max).toDouble() + 2,
                barGroups: [
                  BarChartGroupData(
                    x: 0,
                    barRods: [BarChartRodData(toY: aUsers.toDouble(), width: 18, color: Colors.blue)],
                  ),
                  BarChartGroupData(
                    x: 1,
                    barRods: [BarChartRodData(toY: aMerchants.toDouble(), width: 18, color: Colors.orange)],
                  ),
                  BarChartGroupData(
                    x: 2,
                    barRods: [BarChartRodData(toY: aAdmins.toDouble(), width: 18, color: const Color(0xFFD4AF37))],
                  ),
                ],
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true)),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (v, meta) {
                    final map = {0: 'Users', 1: 'Merchants', 2: 'Admins'};
                        return SideTitleWidget(
                          axisSide: meta.axisSide,
                          child: Text(
                            map[v?.toInt()] ?? '',
                            style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7), fontSize: 12),
                          ),
                        );
                      },
                    ),
                  ),
                  topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCards(int totalUsers, int totalMerchants, int totalAdmins) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 600) {
          // Mobile: stack vertically
          return Column(
            children: [
              _buildInfoCard('Total Users', totalUsers.toString()),
              const SizedBox(height: 8),
              _buildInfoCard('Total Merchants', totalMerchants.toString()),
              const SizedBox(height: 8),
              _buildInfoCard('Total Admins', totalAdmins.toString()),
            ],
          );
        } else {
          // Desktop: horizontal layout
          return Row(
            children: [
              Expanded(child: _buildInfoCard('Total Users', totalUsers.toString())),
              const SizedBox(width: 8),
              Expanded(child: _buildInfoCard('Total Merchants', totalMerchants.toString())),
              const SizedBox(width: 8),
              Expanded(child: _buildInfoCard('Total Admins', totalAdmins.toString())),
            ],
          );
        }
      },
    );
  }

  Widget _buildInfoCard(String title, String value) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF12202B),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7), fontSize: 14),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: const TextStyle(
              color: Colors.cyanAccent,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTableScreen(String title, List<Map<String, dynamic>> data) {
    final filtered = _applySearchAndFilter(data);
    
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 768) {
          // Mobile: card layout
          return _buildMobileTable(title, filtered);
        } else {
          // Desktop: table layout
          return _buildDesktopTable(title, filtered);
        }
      },
    );
  }

  Widget _buildMobileTable(String title, List<Map<String, dynamic>> data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'Manage ${title[0].toUpperCase()}${title.substring(1)}',
            style: const TextStyle(
              color: const Color(0xFFFFFFFF),
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: data.length,
            itemBuilder: (context, index) {
              final row = data[index];
              final id = row['id']?.toString() ?? '';
              final name = row['full_name']?.toString() ?? '-';
              final email = row['email']?.toString() ?? '-';
              final isActive = (row['is_active'] ?? true) == true;
              final emailTextColor = Color(0xFFFFFFFF).withOpacity(0.7);
              
              return Card(
                color: const Color(0xFF1A2332),
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  name,
                                  style: TextStyle(
                                    color: Color(0xFFFFFFFF),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  email,
                                  style: TextStyle(
                                    color: emailTextColor,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: isActive ? Colors.green : Colors.red,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              isActive ? 'Active' : 'Inactive',
                              style: const TextStyle(
                                color: const Color(0xFFFFFFFF),
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
        const SizedBox(height: 12),
                      Row(
                        children: [
                          Text('Status:', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
                          const SizedBox(width: 8),
                          Switch(
                            value: isActive,
                            onChanged: (v) => _toggleStatus(title, id, v),
                            activeColor: Colors.cyanAccent,
                          ),
                          const Spacer(),
                          IconButton(
                            icon: Icon(Icons.refresh, color: Color(0xFFFFFFFF).withOpacity(0.7), size: 20),
                            onPressed: () => _fetchAllData(),
                            tooltip: 'Refresh',
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                            onPressed: () => _deleteUserWithConfirm(id, email),
                            tooltip: 'Delete',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDesktopTable(String title, List<Map<String, dynamic>> data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'Manage ${title[0].toUpperCase()}${title.substring(1)}',
            style: const TextStyle(
              color: const Color(0xFFFFFFFF),
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        Expanded(
          child: Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF0E1A24),
              borderRadius: BorderRadius.circular(10),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: MediaQuery.of(context).size.width - 100,
                ),
              child: DataTable(
                  columnSpacing: 20,
                  headingTextStyle: const TextStyle(
                    color: Colors.cyanAccent,
                    fontWeight: FontWeight.bold,
                  ),
                dataTextStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                columns: const [
                  DataColumn(label: Text('Name')),
                  DataColumn(label: Text('Email')),
                  DataColumn(label: Text('Active')),
                  DataColumn(label: Text('Actions')),
                ],
                  rows: data.map((row) {
                  final id = row['id']?.toString() ?? '';
                  final name = row['full_name']?.toString() ?? '-';
                  final email = row['email']?.toString() ?? '-';
                  final isActive = (row['is_active'] ?? true) == true;
                  return DataRow(cells: [
                    DataCell(Text(name)),
                    DataCell(Text(email)),
                    DataCell(Text(isActive ? 'Active' : 'Inactive')),
                    DataCell(Row(
                        mainAxisSize: MainAxisSize.min,
                      children: [
                        Switch(
                          value: isActive,
                            onChanged: (v) => _toggleStatus(title, id, v),
                          activeColor: Colors.cyanAccent,
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: Icon(Icons.refresh, color: Color(0xFFFFFFFF).withOpacity(0.7)),
                          onPressed: () => _fetchAllData(),
                          tooltip: 'Refresh',
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                          onPressed: () => _deleteUserWithConfirm(id, email),
                          tooltip: 'Delete',
                        ),
                      ],
                    )),
                  ]);
                }).toList(),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // Add new record dialog
  void _showAddDialog() {
    String selectedTable = _selectedIndex == 1
        ? 'admins'
        : _selectedIndex == 2
            ? 'merchants'
            : 'users';
    _nameCtrl.clear();
    _emailCtrl.clear();
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF0C1620),
          title: Text(
            'Add new to ${selectedTable[0].toUpperCase()}${selectedTable.substring(1)}',
            style: const TextStyle(color: const Color(0xFFFFFFFF)),
          ),
          content: Form(
            key: _addFormKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nameCtrl,
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter name' : null,
                  decoration: InputDecoration(
                    hintText: 'Full name',
                    filled: true,
                    fillColor: const Color(0xFF16202A),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  style: const TextStyle(color: const Color(0xFFFFFFFF)),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _emailCtrl,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Enter email';
                    final emailRegex = RegExp(r'^[^@]+@[^@]+\.[^@]+');
                    if (!emailRegex.hasMatch(v.trim())) return 'Enter valid email';
                    return null;
                  },
                  decoration: InputDecoration(
                    hintText: 'Email',
                    filled: true,
                    fillColor: const Color(0xFF16202A),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  style: const TextStyle(color: const Color(0xFFFFFFFF)),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text('Cancel', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
            ),
            ElevatedButton(
              onPressed: () async {
                if (_addFormKey.currentState?.validate() != true) return;
                final name = _nameCtrl.text.trim();
                final email = _emailCtrl.text.trim();
                await _insertRecord(selectedTable, name, email);
                Navigator.of(ctx).pop();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.cyanAccent,
                foregroundColor: Colors.black,
              ),
              child: const Text('Add'),
            ),
          ],
        );
      },
    );
  }

  // Logout functionality
  void _logout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0C1620),
        title: const Text('Logout', style: TextStyle(color: const Color(0xFFFFFFFF))),
        content: Text('Are you sure you want to logout?', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Cancel', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
          ),
          ElevatedButton(
            onPressed: () async {
              await context.read<AppState>().logout();
              if (mounted) {
                Navigator.of(context).pushNamedAndRemoveUntil(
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

  // Settings dialog
  void _showSettingsDialog() {
    showDialog(
      context: context,
      builder: (ctx) => _SettingsDialog(),
    );
  }

  Widget _buildReferralLoansSection() {
    final descriptionTextColor = Color(0xFFFFFFFF).withOpacity(0.7);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF12202B),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.cyanAccent.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.account_balance_wallet, color: Colors.cyanAccent, size: 24),
              SizedBox(width: 12),
              Text(
                'Referral Loans Management',
                style: TextStyle(
                  color: Color(0xFFFFFFFF),
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          SizedBox(height: 16),
          Text(
            'Manage merchant referral loan applications and track their status.',
            style: TextStyle(
              color: descriptionTextColor,
              fontSize: 14,
            ),
          ),
          SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.pushNamed(context, Routes.referralLoans);
              },
              icon: const Icon(Icons.visibility, color: Colors.black),
              label: const Text(
                'View Referral Loans',
                style: TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.cyanAccent,
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Settings Dialog Widget
class _SettingsDialog extends StatefulWidget {
  @override
  _SettingsDialogState createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<_SettingsDialog> {
  bool _loading = true;
  bool _saving = false;
  bool _isEditing = false;
  String _saveStatus = 'saved'; // 'saved', 'saving', 'error'
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final supabase = Supabase.instance.client;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _fetchSuperAdminDetails();
  }

  Future<void> _fetchSuperAdminDetails() async {
    try {
      // Get current user from Supabase auth
      final user = supabase.auth.currentUser;
      if (user != null) {
        // Fetch user details from users table based on current user's role
        final response = await supabase
            .from('users')
            .select('*')
            .eq('id', user.id)
            .single();
        
        if (mounted) {
          setState(() {
            _nameController.text = response['full_name'] ?? '';
            _emailController.text = response['email'] ?? user.email ?? '';
            _phoneController.text = response['phone'] ?? response['phone_number'] ?? '';
            _loading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _nameController.text = '';
            _emailController.text = '';
            _phoneController.text = '';
            _loading = false;
          });
        }
      }
    } catch (e) {
      debugPrint('Error fetching superadmin details: $e');
      if (mounted) {
        setState(() {
          _nameController.text = '';
          _emailController.text = '';
          _phoneController.text = '';
          _loading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _autoSave() {
    if (!_isEditing) return; // Only auto-save when in edit mode
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 1000), () async {
      await _saveChanges();
    });
  }

  Future<void> _saveChanges() async {
    if (_saving) return;
    
    if (mounted) {
      setState(() {
        _saving = true;
        _saveStatus = 'saving';
      });
    }

    try {
      final user = supabase.auth.currentUser;
      if (user != null) {
        await supabase
            .from('users')
            .update({
              'full_name': _nameController.text.trim(),
              'email': _emailController.text.trim(),
              'phone': _phoneController.text.trim(),
            })
            .eq('id', user.id);
        
        if (mounted) {
          setState(() {
            _saveStatus = 'saved';
            _saving = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _saveStatus = 'error';
          _saving = false;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  Widget _buildSaveIndicator() {
    switch (_saveStatus) {
      case 'saving':
        return const SizedBox(
          width: 20,
          height: 20,
          child: Padding(
            padding: EdgeInsets.all(4),
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      case 'saved':
        return const Icon(Icons.check_circle, color: Colors.green, size: 20);
      case 'error':
        return const Icon(Icons.error, color: Colors.red, size: 20);
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF0C1620),
      title: const Text('SuperAdmin Settings', style: TextStyle(color: const Color(0xFFFFFFFF))),
      content: _loading 
          ? const Center(child: CircularProgressIndicator())
          : Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
                  // Name field
            TextFormField(
              controller: _nameController,
              enabled: _isEditing,
              onChanged: (value) => _autoSave(),
              decoration: InputDecoration(
                labelText: 'Full Name',
                filled: true,
                fillColor: const Color(0xFF16202A),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                suffixIcon: _isEditing ? _buildSaveIndicator() : null,
              ),
              style: TextStyle(
                color: _isEditing ? Colors.white : Colors.white70,
              ),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter name' : null,
            ),
            const SizedBox(height: 16),
                  // Email field
            TextFormField(
              controller: _emailController,
              enabled: _isEditing,
              onChanged: (value) => _autoSave(),
              decoration: InputDecoration(
                labelText: 'Email',
                filled: true,
                fillColor: const Color(0xFF16202A),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                suffixIcon: _isEditing ? _buildSaveIndicator() : null,
              ),
              style: TextStyle(
                color: _isEditing ? Colors.white : Colors.white70,
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Enter email';
                final emailRegex = RegExp(r'^[^@]+@[^@]+\.[^@]+');
                if (!emailRegex.hasMatch(v.trim())) return 'Enter valid email';
                return null;
              },
            ),
            const SizedBox(height: 16),
            // Phone field
            TextFormField(
              controller: _phoneController,
              enabled: _isEditing,
              onChanged: (value) => _autoSave(),
              decoration: InputDecoration(
                labelText: 'Phone',
                filled: true,
                fillColor: const Color(0xFF16202A),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                suffixIcon: _isEditing ? _buildSaveIndicator() : null,
              ),
              style: TextStyle(
                color: _isEditing ? Colors.white : Colors.white70,
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Enter phone number';
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        if (!_isEditing) ...[
          TextButton(
            onPressed: () => setState(() => _isEditing = true),
            child: const Text('Edit', style: TextStyle(color: Colors.cyanAccent)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('Close', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
          ),
        ],
        if (_isEditing) ...[
          TextButton(
            onPressed: () {
              setState(() => _isEditing = false);
              _fetchSuperAdminDetails(); // Reset to original values
            },
            child: Text('Cancel', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
          ),
          ElevatedButton(
            onPressed: () async {
              if (_formKey.currentState?.validate() == true) {
                await _saveChanges();
                if (_saveStatus == 'saved') {
                  setState(() => _isEditing = false);
                  Navigator.of(context).pop();
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.cyanAccent,
              foregroundColor: Colors.black,
            ),
            child: const Text('Save Changes'),
          ),
        ],
      ],
    );
  }
}