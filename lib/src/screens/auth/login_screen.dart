import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../app_state.dart';
import '../../routes.dart';
import '../../providers/cart_provider.dart';
import '../../services/saved_accounts_service.dart';
import '../../l10n/app_localizations.dart';
import 'local_signup.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  String? _error;
  bool _obscurePassword = true;
  bool _isLoading = false; // Add loading state to prevent multiple submissions

  Future<void> _login() async {
    // Prevent multiple simultaneous login attempts
    if (_isLoading) {
      debugPrint('⚠️ Login already in progress, ignoring duplicate request');
      return;
    }

    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    
    if (email.isEmpty || password.isEmpty) {
      setState(() => _error = AppLocalizations.of(context).pleaseEnterEmailPassword);
      return;
    }

    // Set loading state
    setState(() {
      _isLoading = true;
      _error = null; // Clear previous errors
    });

    try {
      // Use local sign-in
      final result = await LocalSignup.signInUser(
        email: email,
        password: password,
      );

      if (!result.isSuccess) {
        setState(() {
          _error = result.message;
          _isLoading = false;
        });
        return;
      }

      // Get user details from current session (since we're using Supabase)
      final userData = await LocalSignup.getCurrentUser();
      if (userData == null) {
        setState(() {
          _error = AppLocalizations.of(context).userSessionNotFound;
          _isLoading = false;
        });
        return;
      }

      // Create AppUser object with migrated UUID if needed
      final userId = LocalSignup.migrateUserIdIfNeeded(userData['id'] as String);
      final userRole = _getUserRole(userData['role'] as String);
      
      debugPrint('User role from database: ${userData['role']}');
      debugPrint('Converted to UserRole: $userRole');
      
      final appUser = AppUser(
        id: userId,
        email: userData['email'] as String,
        name: userData['full_name'] as String,
        role: userRole,
      );

      context.read<AppState>().setUser(appUser);
      
      // Save account to saved accounts list with password for quick switching
      await SavedAccountsService.saveAccount(
        id: userId,
        email: userData['email'] as String,
        name: userData['full_name'] as String,
        role: userData['role'] as String,
        avatarUrl: userData['avatar_url'] as String?,
        password: password, // Save password for quick switching
      );
      
      // Refresh cart for the logged-in user
      context.read<CartProvider>().refreshCart();

      // Check if this is a first-time login (for merchants and admins created by superadmin)
      if (appUser.role == UserRole.merchant || appUser.role == UserRole.nbfcAdmin) {
        // Check if user needs to update password (first login or using dummy password)
        final isFirstLogin = userData['is_first_login'] == true;
        final isUsingDummyPassword = password == 'TempPass123!' || password == 'dummy123' || password == 'password123';
        
        debugPrint('First login: $isFirstLogin, Using dummy password: $isUsingDummyPassword');
        
        if (isFirstLogin || isUsingDummyPassword) {
          debugPrint('Redirecting to password update screen');
          
          // For NBFC admins, use the specialized password change screen
          if (appUser.role == UserRole.nbfcAdmin) {
            Navigator.pushReplacementNamed(context, Routes.nbfcAdminPasswordChange);
          } else {
            // For merchants and other users, use the general password update screen
            Navigator.pushReplacementNamed(context, Routes.passwordUpdate);
          }
          // Loading state will be reset by navigation, but ensure it's reset here too
          if (mounted) {
            setState(() => _isLoading = false);
          }
          return;
        }
      }

      debugPrint('Navigating based on role: $userRole');
      
      switch (appUser.role) {
        case UserRole.user:
          debugPrint('Navigating to user home');
          Navigator.pushReplacementNamed(context, Routes.userHome);
          break;
        case UserRole.merchant:
          debugPrint('Navigating to merchant home');
          Navigator.pushReplacementNamed(context, Routes.merchantHome);
          break;
        case UserRole.nbfcAdmin:
          debugPrint('Navigating to NBFC admin home');
          Navigator.pushReplacementNamed(context, Routes.nbfcHome);
          break;
        case UserRole.superadmin:
          debugPrint('Navigating to superadmin home');
          Navigator.pushReplacementNamed(context, Routes.superadminHome);
          break;
      }
      // Loading state will be reset by navigation
      if (mounted) {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      debugPrint('Login error: $e');
      setState(() {
        _error = 'Login failed: ${e.toString()}';
        _isLoading = false;
      });
    }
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

  @override
  Widget build(BuildContext context) {
    final roleText = "Account";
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
                      "Welcome Back",
                      style: GoogleFonts.inter(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFFFFFFFF),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "Sign in to your account",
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
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 8),
                        Text(
                          "Sign In",
                          style: GoogleFonts.inter(
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFFFFFFF),
                          ),
                        ),
                        const SizedBox(height: 24),
                        // Email or Mobile Field
                        TextFormField(
                          controller: _emailController,
                          style: GoogleFonts.inter(color: const Color(0xFFFFFFFF)),
                          decoration: InputDecoration(
                            labelText: "Email or Mobile",
                            hintText: "Enter email or mobile number",
                            prefixIcon: const Icon(
                              Icons.email_outlined,
                              color: Color(0xFFD4AF37),
                            ),
                            filled: true,
                            fillColor: const Color(0xFF2F2F2F),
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
                          validator: (v) {
                            final value = v?.trim() ?? '';
                            if (value.isEmpty) return 'Email or mobile is required';
                            final isEmail = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value);
                            final isPhone = RegExp(r'^[0-9+()\-\s]{6,}$').hasMatch(value);
                            if (!isEmail && !isPhone) return 'Enter a valid email or mobile number';
                            return null;
                          },
                        ),
                        const SizedBox(height: 20),
                        // Password Field
                        TextFormField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          style: GoogleFonts.inter(color: const Color(0xFFFFFFFF)),
                          decoration: InputDecoration(
                            labelText: "Password",
                            hintText: "Enter your password",
                            prefixIcon: const Icon(
                              Icons.lock_outlined,
                              color: Color(0xFFD4AF37),
                            ),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                color: const Color(0xFFBDBDBD),
                              ),
                              onPressed: () {
                                setState(() {
                                  _obscurePassword = !_obscurePassword;
                                });
                              },
                            ),
                            filled: true,
                            fillColor: const Color(0xFF2F2F2F),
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
                          validator: (v) {
                            final value = v ?? '';
                            if (value.isEmpty) return 'Password is required';
                            if (value.length < 6) return 'Minimum 6 characters';
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        if (_error != null)
                          Container(
                            padding: const EdgeInsets.all(12),
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              color: Colors.red.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.red.shade300),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.error_outline, color: Colors.red.shade300, size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _error!,
                                    style: GoogleFonts.inter(
                                      color: Colors.red.shade300,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () {
                              Navigator.pushNamed(context, Routes.forgotPassword);
                            },
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              t.forgotPassword,
                              style: GoogleFonts.inter(
                                color: const Color(0xFFD4AF37),
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        // Sign In Button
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
                          onPressed: _isLoading ? null : _login, // Disable button when loading
                          child: _isLoading
                              ? SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                  ),
                                )
                              : Text(
                                  "${t.signInTo} $roleText",
                                  style: GoogleFonts.inter(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                        ),
                        const SizedBox(height: 24),
                        // Sign Up Link
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              "${t.dontHaveAccount} ",
                              style: GoogleFonts.inter(
                                color: const Color(0xFFBDBDBD),
                                fontSize: 14,
                              ),
                            ),
                            GestureDetector(
                              onTap: () => Navigator.pushNamed(context, Routes.signup),
                              child: Text(
                                t.signUp,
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
            ),
          ],
        ),
      ),
    );
  }
}
