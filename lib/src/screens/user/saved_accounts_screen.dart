import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../app_state.dart';
import '../../routes.dart';
import '../../screens/auth/local_signup.dart';
import '../../services/saved_accounts_service.dart';
import '../../providers/cart_provider.dart';

/// Screen to display and switch between saved accounts
class SavedAccountsScreen extends StatefulWidget {
  const SavedAccountsScreen({super.key});

  @override
  State<SavedAccountsScreen> createState() => _SavedAccountsScreenState();
}

class _SavedAccountsScreenState extends State<SavedAccountsScreen> {
  List<Map<String, dynamic>> _savedAccounts = [];
  bool _loading = true;
  String? _currentUserEmail;

  @override
  void initState() {
    super.initState();
    _loadAccounts();
  }

  Future<void> _loadAccounts() async {
    setState(() {
      _loading = true;
    });

    try {
      final accounts = await SavedAccountsService.getSavedAccounts();
      final currentUser = context.read<AppState>().currentUser;
      
      setState(() {
        _savedAccounts = accounts;
        _currentUserEmail = currentUser?.email;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _switchToAccount(Map<String, dynamic> account) async {
    try {
      // Show loading
      if (!mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CircularProgressIndicator(),
        ),
      );

      // Get saved password for this account
      final password = await SavedAccountsService.getPasswordForAccount(account['email']);
      
      if (password == null || password.isEmpty) {
        // No saved password, navigate to login
        if (!mounted) return;
        Navigator.pop(context); // Close loading
        Navigator.pushNamedAndRemoveUntil(
          context,
          Routes.login,
          (route) => false,
        );
        return;
      }

      // Sign in with saved credentials
      final result = await LocalSignup.signInUser(
        email: account['email'],
        password: password,
      );

      if (!result.isSuccess) {
        // Password might have changed, navigate to login
        if (!mounted) return;
        Navigator.pop(context); // Close loading
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Unable to switch automatically. Please enter password.'),
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 2),
          ),
        );
        Navigator.pushNamedAndRemoveUntil(
          context,
          Routes.login,
          (route) => false,
        );
        return;
      }

      // Get user details
      final userData = await LocalSignup.getCurrentUser();
      if (userData == null) {
        if (!mounted) return;
        Navigator.pop(context);
        return;
      }

      // Create AppUser
      final userId = LocalSignup.migrateUserIdIfNeeded(userData['id'] as String);
      final userRole = _getUserRole(userData['role'] as String);
      
      final appUser = AppUser(
        id: userId,
        email: userData['email'] as String,
        name: userData['full_name'] as String,
        role: userRole,
      );

      // Update AppState
      context.read<AppState>().setUser(appUser);
      
      // Refresh cart
      context.read<CartProvider>().refreshCart();

      // Update saved account
      await SavedAccountsService.saveAccount(
        id: userId,
        email: userData['email'] as String,
        name: userData['full_name'] as String,
        role: userData['role'] as String,
        avatarUrl: userData['avatar_url'] as String?,
        password: password, // Keep the password
      );

      // Navigate to appropriate home screen
      if (!mounted) return;
      Navigator.pop(context); // Close loading
      
      switch (appUser.role) {
        case UserRole.user:
          Navigator.pushNamedAndRemoveUntil(
            context,
            Routes.userHome,
            (route) => false,
          );
          break;
        case UserRole.merchant:
          Navigator.pushNamedAndRemoveUntil(
            context,
            Routes.merchantHome,
            (route) => false,
          );
          break;
        case UserRole.nbfcAdmin:
          Navigator.pushNamedAndRemoveUntil(
            context,
            Routes.nbfcHome,
            (route) => false,
          );
          break;
        case UserRole.superadmin:
          Navigator.pushNamedAndRemoveUntil(
            context,
            Routes.superadminHome,
            (route) => false,
          );
          break;
      }
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context); // Close loading if still open
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error switching account: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  UserRole _getUserRole(String role) {
    switch (role) {
      case 'super_admin':
        return UserRole.superadmin;
      case 'merchant':
        return UserRole.merchant;
      case 'nbfc_admin':
        return UserRole.nbfcAdmin;
      case 'user':
      default:
        return UserRole.user;
    }
  }

  Future<void> _removeAccount(Map<String, dynamic> account) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1F1F1F),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(
            color: Color(0xFF2F2F2F),
            width: 1,
          ),
        ),
        title: Text(
          'Remove Account',
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: const Color(0xFFFFFFFF),
          ),
        ),
        content: Text(
          'Remove ${account['name']} (${account['email']}) from saved accounts?',
          style: GoogleFonts.inter(
            fontSize: 14,
            color: const Color(0xFFBDBDBD),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'Cancel',
              style: GoogleFonts.inter(
                color: const Color(0xFFBDBDBD),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'Remove',
              style: GoogleFonts.inter(
                color: Colors.red.shade400,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await SavedAccountsService.removeAccount(account['email']);
      _loadAccounts();
    }
  }

  String _getInitials(String name) {
    if (name.isEmpty || name.trim().isEmpty) return '?';
    final parts = name.trim().split(' ').where((part) => part.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      if (parts[0].isEmpty) return '?';
      return parts[0][0].toUpperCase();
    }
    final first = parts[0].isNotEmpty ? parts[0][0] : '';
    final last = parts[parts.length - 1].isNotEmpty ? parts[parts.length - 1][0] : '';
    if (first.isEmpty && last.isEmpty) return '?';
    return (first + last).toUpperCase();
  }

  String _getRoleDisplayName(String role) {
    switch (role) {
      case 'user':
        return 'User';
      case 'merchant':
        return 'Merchant';
      case 'nbfc_admin':
        return 'NBFC Admin';
      case 'super_admin':
        return 'Super Admin';
      default:
        return role;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1F1F1F),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFFFFFFFF)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Switch Account',
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: const Color(0xFFFFFFFF),
          ),
        ),
        centerTitle: false,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Add Account Button
                Container(
                  margin: const EdgeInsets.all(16),
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pushNamedAndRemoveUntil(
                        context,
                        Routes.login,
                        (route) => false,
                      );
                    },
                    icon: const Icon(Icons.add, color: const Color(0xFFFFFFFF)),
                    label: Text(
                      'Add Account',
                      style: GoogleFonts.inter(
                        color: const Color(0xFFFFFFFF),
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFD4AF37),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 16,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                // Accounts List
                Expanded(
                  child: _savedAccounts.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.account_circle_outlined,
                                size: 64,
                                color: const Color(0xFFBDBDBD),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'No saved accounts',
                                style: GoogleFonts.inter(
                                  fontSize: 18,
                                  color: const Color(0xFFBDBDBD),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Add an account to switch quickly',
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  color: const Color(0xFFBDBDBD),
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: _savedAccounts.length,
                          itemBuilder: (context, index) {
                            final account = _savedAccounts[index];
                            final isCurrent = account['email'] == _currentUserEmail;
                            
                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              color: const Color(0xFF1F1F1F),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: isCurrent
                                    ? const BorderSide(
                                        color: Color(0xFFD4AF37),
                                        width: 2,
                                      )
                                    : const BorderSide(
                                        color: Color(0xFF2F2F2F),
                                        width: 1,
                                      ),
                              ),
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                leading: CircleAvatar(
                                  radius: 28,
                                  backgroundColor: const Color(0xFFD4AF37),
                                  backgroundImage: account['avatarUrl'] != null &&
                                          account['avatarUrl'].toString().isNotEmpty
                                      ? NetworkImage(account['avatarUrl'])
                                      : null,
                                  child: account['avatarUrl'] == null ||
                                          account['avatarUrl'].toString().isEmpty
                                      ? Text(
                                          _getInitials(account['name'] ?? '?'),
                                          style: GoogleFonts.inter(
                                            color: const Color(0xFFFFFFFF),
                                            fontSize: 18,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        )
                                      : null,
                                ),
                                title: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        account['name'] ?? 'Unknown',
                                        style: GoogleFonts.inter(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFFFFFFFF),
                                        ),
                                      ),
                                    ),
                                    if (isCurrent)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFD4AF37),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          'Current',
                                          style: GoogleFonts.inter(
                                            color: const Color(0xFFFFFFFF),
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const SizedBox(height: 4),
                                    Text(
                                      account['email'] ?? '',
                                      style: GoogleFonts.inter(
                                        fontSize: 14,
                                        color: const Color(0xFFBDBDBD),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _getRoleDisplayName(account['role'] ?? 'user'),
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        color: const Color(0xFFBDBDBD),
                                      ),
                                    ),
                                  ],
                                ),
                                trailing: PopupMenuButton(
                                  icon: const Icon(Icons.more_vert, color: Color(0xFFBDBDBD)),
                                  color: const Color(0xFF1F1F1F),
                                  itemBuilder: (context) => [
                                    if (!isCurrent)
                                      PopupMenuItem(
                                        child: Row(
                                          children: [
                                            const Icon(Icons.swap_horiz,
                                                color: Color(0xFFD4AF37)),
                                            const SizedBox(width: 8),
                                            Text(
                                              'Switch',
                                              style: GoogleFonts.inter(
                                                color: const Color(0xFFFFFFFF),
                                              ),
                                            ),
                                          ],
                                        ),
                                        onTap: () => _switchToAccount(account),
                                      ),
                                    PopupMenuItem(
                                      child: Row(
                                        children: [
                                          const Icon(Icons.delete_outline,
                                              color: Colors.red),
                                          const SizedBox(width: 8),
                                          Text(
                                            'Remove',
                                            style: GoogleFonts.inter(
                                              color: Colors.red,
                                            ),
                                          ),
                                        ],
                                      ),
                                      onTap: () => _removeAccount(account),
                                    ),
                                  ],
                                ),
                                onTap: isCurrent
                                    ? null
                                    : () => _switchToAccount(account),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}

