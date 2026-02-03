import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../app_state.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../routes.dart';
import '../auth/local_signup.dart';

class NbfcAdminPasswordChangeScreen extends StatefulWidget {
  const NbfcAdminPasswordChangeScreen({super.key});

  @override
  State<NbfcAdminPasswordChangeScreen> createState() => _NbfcAdminPasswordChangeScreenState();
}

class _NbfcAdminPasswordChangeScreenState extends State<NbfcAdminPasswordChangeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  
  bool _isLoading = false;
  bool _obscureNewPassword = true;
  bool _obscureConfirmPassword = true;
  String? _error;

  @override
  void dispose() {
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String _hashPassword(String password) {
    // Simple hash function for demo purposes
    // In production, use proper hashing like bcrypt
    return password.hashCode.toString();
  }

  Future<void> _changePassword() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      // Get current user
      final appState = context.read<AppState>();
      final currentUser = appState.currentUser;
      
      if (currentUser == null) {
        throw Exception('No current user found');
      }

      // Update password in local storage
      final updatedUser = await LocalSignup.getCurrentUser();
      if (updatedUser != null) {
        // Update the session data with new password hash
        updatedUser['password_hash'] = _hashPassword(_newPasswordController.text);
        updatedUser['is_first_login'] = false; // Mark as no longer first login
        await LocalSignup.updateCurrentUser(updatedUser);
        // Reflect first-login completion in server users table as well
        try {
          final supabase = Supabase.instance.client;
          await supabase.from('users').update({'is_first_login': false}).eq('id', updatedUser['id']);
        } catch (_) {}
        
        // Update AppState with the updated user
        final updatedAppUser = AppUser(
          id: updatedUser['id'] as String,
          email: updatedUser['email'] as String,
          name: updatedUser['full_name'] as String,
          role: _getUserRole(updatedUser['role'] as String),
        );
        appState.setUser(updatedAppUser);
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Password changed successfully! Please login with your new password.'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 3),
            ),
          );

          // Navigate to login screen after a short delay
          Future.delayed(const Duration(seconds: 2), () async {
            if (mounted) {
              // Clear the current user from AppState
              await appState.logout();
              // Navigate to login screen
              if (mounted) {
                Navigator.pushNamedAndRemoveUntil(
                  context, 
                  Routes.login, 
                  (route) => false
                );
              }
            }
          });
        }
      } else {
        throw Exception('User session not found');
      }
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  UserRole _getUserRole(String role) {
    switch (role) {
      case 'nbfc_admin':
        return UserRole.nbfcAdmin;
      case 'merchant':
        return UserRole.merchant;
      case 'super_admin':
        return UserRole.superadmin;
      default:
        return UserRole.user;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0C1620),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                const SizedBox(height: 40),
                
                // Header
                Column(
                  children: [
                    Icon(
                      Icons.security,
                      size: 64,
                      color: Colors.cyanAccent,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Change Your Password',
                      style: GoogleFonts.inter(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFFFFFFFF),
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'For security reasons, you must change your temporary password before accessing the admin panel.',
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        color: Color(0xFFFFFFFF).withOpacity(0.7),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
                
                const SizedBox(height: 48),
                
                // New Password Field
                TextFormField(
                  controller: _newPasswordController,
                  obscureText: _obscureNewPassword,
                  style: const TextStyle(color: const Color(0xFFFFFFFF)),
                  decoration: InputDecoration(
                    labelText: 'New Password',
                    labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                    filled: true,
                    fillColor: const Color(0xFF16202A),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    prefixIcon: const Icon(Icons.lock_outline, color: Colors.cyanAccent),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureNewPassword ? Icons.visibility_off : Icons.visibility,
                        color: Color(0xFFFFFFFF).withOpacity(0.7),
                      ),
                      onPressed: () {
                        setState(() {
                          _obscureNewPassword = !_obscureNewPassword;
                        });
                      },
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter a new password';
                    }
                    if (value.length < 8) {
                      return 'Password must be at least 8 characters';
                    }
                    return null;
                  },
                ),
                
                const SizedBox(height: 20),
                
                // Confirm Password Field
                TextFormField(
                  controller: _confirmPasswordController,
                  obscureText: _obscureConfirmPassword,
                  style: const TextStyle(color: const Color(0xFFFFFFFF)),
                  decoration: InputDecoration(
                    labelText: 'Confirm New Password',
                    labelStyle: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7)),
                    filled: true,
                    fillColor: const Color(0xFF16202A),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    prefixIcon: const Icon(Icons.lock_outline, color: Colors.cyanAccent),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureConfirmPassword ? Icons.visibility_off : Icons.visibility,
                        color: Color(0xFFFFFFFF).withOpacity(0.7),
                      ),
                      onPressed: () {
                        setState(() {
                          _obscureConfirmPassword = !_obscureConfirmPassword;
                        });
                      },
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please confirm your new password';
                    }
                    if (value != _newPasswordController.text) {
                      return 'Passwords do not match';
                    }
                    return null;
                  },
                ),
                
                const SizedBox(height: 24),
                
                // Error Message
                if (_error != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red.withOpacity(0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline, color: Colors.red, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _error!,
                            style: GoogleFonts.inter(
                              color: Colors.red,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                
                const SizedBox(height: 32),
                
                // Change Password Button
                ElevatedButton(
                  onPressed: _isLoading ? null : _changePassword,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.cyanAccent,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            color: Colors.black,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(
                          'Change Password',
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
                
                const SizedBox(height: 24),
                
                // Security Tips
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.blue.withOpacity(0.3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.info_outline, color: Colors.blue, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            'Password Requirements',
                            style: GoogleFonts.inter(
                              color: Colors.blue,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '• At least 8 characters long\n• Mix of letters, numbers, and symbols\n• Avoid common passwords\n• Keep it secure and confidential',
                        style: GoogleFonts.inter(
                          color: Color(0xFFFFFFFF).withOpacity(0.7),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                
                const SizedBox(height: 16),
                
                // Footer
                Text(
                  'After changing your password, you will be redirected to the login screen to sign in with your new credentials.',
                  style: GoogleFonts.inter(
                    color: Color(0xFFFFFFFF).withOpacity(0.6),
                    fontSize: 12,
                  ),
                  textAlign: TextAlign.center,
                ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}




