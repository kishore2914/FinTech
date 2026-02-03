import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../app_state.dart';
import '../../l10n/app_localizations.dart';
import 'local_signup.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _nameController = TextEditingController();
  final _mobileController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      body: SafeArea(
        child: Column(
          children: [
            // Purple Header Section
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    const Color(0xFFD4AF37),
                    const Color(0xFFB8941F),
                  ],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(32.0),
                child: Column(
                  children: [
                    const SizedBox(height: 20),
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: Color(0xFFD4AF37).withOpacity(0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.account_balance_wallet_rounded,
                        size: 40,
                        color: Color(0xFFFFFFFF),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      "Create Account",
                      style: GoogleFonts.inter(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFFFFFFFF),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "Sign Up",
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        color: Color(0xFFFFFFFF).withOpacity(0.9),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
            // Dark Card Section - Full Size
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: Color(0xFF1F1F1F),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 8),
                      Text(
                        "Sign Up",
                        style: GoogleFonts.inter(
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFFFFFFF),
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Full Name Field
                      _buildTextField(
                        controller: _nameController,
                        label: t.fullName,
                        hint: t.enterName,
                        icon: Icons.person_outline,
                      ),
                      const SizedBox(height: 16),
                      // Mobile Number Field
                      _buildTextField(
                        controller: _mobileController,
                        label: t.phone,
                        hint: t.enterPhone,
                        icon: Icons.phone_outlined,
                        keyboardType: TextInputType.phone,
                      ),
                      const SizedBox(height: 16),
                      // Email Field
                      _buildTextField(
                        controller: _emailController,
                        label: t.email,
                        hint: t.enterEmail,
                        icon: Icons.email_outlined,
                        keyboardType: TextInputType.emailAddress,
                      ),
                      const SizedBox(height: 16),
                      // Password Field
                      _buildTextField(
                        controller: _passwordController,
                        label: t.password,
                        hint: t.enterPassword,
                        icon: Icons.lock_outline,
                        obscure: _obscurePassword,
                        toggleVisibility: () {
                          setState(() => _obscurePassword = !_obscurePassword);
                        },
                      ),
                      const SizedBox(height: 16),
                      // Confirm Password Field
                      _buildTextField(
                        controller: _confirmPasswordController,
                        label: t.confirmPassword,
                        hint: t.confirmPassword,
                        icon: Icons.lock_outline,
                        obscure: _obscureConfirm,
                        toggleVisibility: () {
                          setState(() => _obscureConfirm = !_obscureConfirm);
                        },
                      ),
                      const SizedBox(height: 28),
                      // Sign Up Button
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFD4AF37),
                          foregroundColor: const Color(0xFFFFFFFF),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 2,
                        ),
                        onPressed: _handleSignUp,
                        child: Text(
                          t.signUp,
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Sign In Link
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            "${t.alreadyHaveAccount} ",
                            style: GoogleFonts.inter(
                              color: const Color(0xFFBDBDBD),
                              fontSize: 14,
                            ),
                          ),
                          GestureDetector(
                            onTap: () => Navigator.pop(context),
                            child: Text(
                              t.signIn,
                              style: GoogleFonts.inter(
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFFD4AF37),
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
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

  /// Handles local signup logic
  Future<void> _handleSignUp() async {
    final name = _nameController.text.trim();
    final mobile = _mobileController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final confirmPassword = _confirmPasswordController.text.trim();

    // Validate all required fields
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your full name')),
      );
      return;
    }

    if (mobile.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your phone number')),
      );
      return;
    }

    // Validate phone number format (should have at least 10 digits)
    final phoneDigits = mobile.replaceAll(RegExp(r'\D'), '');
    if (phoneDigits.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid phone number (at least 10 digits)')),
      );
      return;
    }

    if (email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your email address')),
      );
      return;
    }

    if (password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a password')),
      );
      return;
    }

    if (password != confirmPassword) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Passwords do not match')),
      );
      return;
    }

    // Show loading indicator
    if (context.mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    // Use local signup method (completely offline, no Supabase at all)
    // All new signups are created as regular users only
    final result = await LocalSignup.signUpUser(
      email: email,
      password: password,
      fullName: name,
      phone: mobile,
      role: 'user', // Always create as regular user
    );

    // Hide loading indicator
    if (context.mounted) {
      Navigator.pop(context); // Close loading dialog
    }

    // Handle result
    if (result.isSuccess) {
      if (context.mounted) {
        // Update AppState with the new user data
        try {
          final userData = await LocalSignup.getCurrentUser();
          if (userData != null) {
            final userId = LocalSignup.migrateUserIdIfNeeded(userData['id'] as String);
            final userRole = _getUserRole(userData['role'] as String);
            
            final appUser = AppUser(
              id: userId,
              email: userData['email'] as String,
              name: userData['full_name'] as String? ?? name, // Use signup name if not in userData
              role: userRole,
            );
            
            context.read<AppState>().setUser(appUser);
            debugPrint('✅ AppState updated after signup - Name: ${appUser.name}, Email: ${appUser.email}');
          }
        } catch (e) {
          debugPrint('⚠️ Error updating AppState after signup: $e');
          // Continue anyway - user can still use the app
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.message),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 3),
          ),
        );
        Navigator.pop(context); // Close signup screen
      }
    } else {
      if (context.mounted) {
        // Show detailed error message
        final errorMessage = result.message;
        final isRLSError = errorMessage.toLowerCase().contains('rls') || 
                          errorMessage.toLowerCase().contains('row-level security');
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isRLSError 
                ? 'Setup Error: Please run FIX_USER_PROFILES_RLS.sql in Supabase SQL Editor'
                : errorMessage
            ),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
            action: isRLSError ? SnackBarAction(
              label: 'View Details',
              textColor: const Color(0xFFFFFFFF),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Setup Required'),
                    content: Text(
                      'To fix this issue:\n\n'
                      '1. Open Supabase Dashboard\n'
                      '2. Go to SQL Editor\n'
                      '3. Run the script: FIX_USER_PROFILES_RLS.sql\n'
                      '4. This will allow user signup to work properly\n\n'
                      'Error details:\n$errorMessage'
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('OK'),
                      ),
                    ],
                  ),
                );
              },
            ) : null,
          ),
        );
      }
    }
  }

  // Helper widget for text fields
  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    bool obscure = false,
    TextInputType keyboardType = TextInputType.text,
    VoidCallback? toggleVisibility,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      style: GoogleFonts.inter(color: const Color(0xFFFFFFFF)),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, color: const Color(0xFFD4AF37)),
        suffixIcon: toggleVisibility != null
            ? IconButton(
                icon: Icon(
                  obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  color: const Color(0xFFBDBDBD),
                ),
                onPressed: toggleVisibility,
              )
            : null,
        filled: true,
        fillColor: const Color(0xFF2F2F2F),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFD4AF37), width: 2),
        ),
        labelStyle: GoogleFonts.inter(color: const Color(0xFFBDBDBD)),
        hintStyle: GoogleFonts.inter(color: const Color(0xFFBDBDBD)),
      ),
    );
  }

  /// Convert string role to UserRole enum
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
}
