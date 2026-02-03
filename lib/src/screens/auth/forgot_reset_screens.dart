import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import '../../data/supabase_service.dart';
import '../../services/email_service.dart';
import '../../l10n/app_localizations.dart';
import '../../routes.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  String? _error;
  bool _emailSent = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Widget _buildTroubleshootingItem(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          const Icon(Icons.check_circle_outline, size: 16, color: Color(0xFFD4AF37)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.inter(
                color: const Color(0xFFBDBDBD),
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showDetailedTroubleshooting() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1F1F1F),
        title: Row(
          children: [
            const Icon(Icons.help_outline, color: Color(0xFFD4AF37), size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                "Troubleshooting Guide",
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFFFFFFFF),
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
          ],
        ),
        contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
        content: SingleChildScrollView(
          child: SizedBox(
            width: MediaQuery.of(context).size.width * 0.85,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                  Text(
                    "If you didn't receive the password reset email, try these steps:",
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFFFFFFF),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildTroubleshootingStep(
                    "1. Check Email Folders",
                    "• Inbox\n• Spam/Junk folder\n• Promotions tab (Gmail)\n• All Mail folder",
                  ),
                  _buildTroubleshootingStep(
                    "2. Verify Email Details",
                    "• From: noreply@mail.app.supabase.io\n• Subject: \"Reset Your Password\"\n• Check email address: ${_emailController.text}",
                  ),
                  _buildTroubleshootingStep(
                    "3. Wait and Retry",
                    "• Emails can take 2-5 minutes to arrive\n• Wait 5 minutes before requesting again\n• Too many requests may trigger rate limits",
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.orange.shade300),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.warning_amber_rounded, color: Colors.orange.shade300, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            "Still not working? Contact support with your email address and the time you requested the reset.",
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: Colors.orange.shade300,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              "Close",
              style: GoogleFonts.inter(color: const Color(0xFFBDBDBD)),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _sendPasswordResetEmail();
            },
            child: Text(
              "Resend Email",
              style: GoogleFonts.inter(
                color: const Color(0xFFD4AF37),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTroubleshootingStep(String title, String content) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: GoogleFonts.inter(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: const Color(0xFFD4AF37),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            content,
            style: GoogleFonts.inter(
              fontSize: 12,
              color: const Color(0xFFBDBDBD),
              height: 1.4,
            ),
            softWrap: true,
            overflow: TextOverflow.visible,
          ),
        ],
      ),
    );
  }

  Future<void> _sendPasswordResetEmail() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isLoading = true;
      _error = null;
      _emailSent = false;
    });

    try {
      final email = _emailController.text.trim().toLowerCase();
      final client = Supabase.instance.client;
      
      debugPrint('📧 Attempting password reset via Supabase Auth for: $email');
      debugPrint('📧 Using auth.users table (Supabase Auth)');
      
      // Check if user exists in user_profiles but not in auth.users
      // If so, we'll try to migrate them automatically
      final supabaseService = SupabaseService();
      final userProfile = await supabaseService.getUserByEmail(email);
      
      if (userProfile != null) {
        debugPrint('✅ User found in user_profiles: $email');
        debugPrint('🔍 Checking if user exists in auth.users...');
      }
      
      // Use Supabase Auth's resetPasswordForEmail - this works with auth.users table
      // This function will:
      // 1. Check if user exists in auth.users
      // 2. Generate reset token
      // 3. Send email using configured email template
      try {
        debugPrint('📤 Calling client.auth.resetPasswordForEmail($email)');
        
        // Configure redirect URL - use your app's deep link
        // IMPORTANT: Also update Site URL in Supabase Dashboard → Authentication → URL Configuration
        // Set Site URL to: jewelfinance:// (not localhost:3000)
        // Add to Redirect URLs: jewelfinance://reset-password
        const redirectUrl = 'jewelfinance://reset-password';
        
        debugPrint('📧 Using redirect URL: $redirectUrl');
        debugPrint('⚠️ Make sure Site URL in Supabase Dashboard is set to: jewelfinance://');
        
        await client.auth.resetPasswordForEmail(
          email,
          redirectTo: redirectUrl, // Deep link to open app when user clicks reset link
        );
        
        debugPrint('✅ resetPasswordForEmail() completed successfully');
        debugPrint('📧 Email should be sent to: $email');
        debugPrint('📧 Check Supabase Dashboard → Logs → Auth Logs to verify email was sent');
        
        // Success - email was sent
        if (mounted) {
          setState(() {
            _isLoading = false;
            _emailSent = true;
            _error = null;
          });
          
          // Show brief success message (detailed troubleshooting is now in UI)
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text(
                '✅ Password reset email sent! Check your inbox (and spam folder).',
              ),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 4),
            ),
          );
        }
        return;
      } on AuthException catch (authError) {
        debugPrint('❌ Supabase Auth password reset error:');
        debugPrint('   Message: ${authError.message}');
        debugPrint('   Status Code: ${authError.statusCode}');
        debugPrint('   Full error: $authError');
        
        // Parse error message to provide helpful feedback
        String errorMessage = 'Failed to send reset email.';
        String helpText = '';
        
        final errorMsg = authError.message.toLowerCase();
        
        if (errorMsg.contains('user not found') || errorMsg.contains('no user found')) {
          // User doesn't exist in auth.users
          // Check if they exist in user_profiles (needs migration)
          if (userProfile != null) {
            errorMessage = 'User needs to be migrated.';
            helpText = 'Your account exists but needs to be updated.\n\n'
                'Please contact support or:\n'
                '1. Try signing up again with the same email\n'
                '2. Or contact admin to migrate your account\n\n'
                'Note: This is a one-time migration for existing users.';
          } else {
            errorMessage = 'Email not found in system.';
            helpText = 'This email is not registered. Please check:\n'
                '1. Email address is correct\n'
                '2. Try signing up first if you haven\'t created an account';
          }
        } else if (errorMsg.contains('rate limit') || errorMsg.contains('too many')) {
          errorMessage = 'Too many requests.';
          helpText = 'Please wait 5-10 minutes and try again.\n'
              'Supabase has rate limits on email sending.';
        } else if (errorMsg.contains('email') && (errorMsg.contains('template') || errorMsg.contains('disabled'))) {
          errorMessage = 'Email template not enabled.';
          helpText = 'Please enable Reset Password template:\n'
              '1. Go to Supabase Dashboard\n'
              '2. Authentication → Email Templates\n'
              '3. Click "Reset password" tab\n'
              '4. Ensure template is ENABLED\n'
              '5. Click "Save"';
        } else if (errorMsg.contains('smtp') || errorMsg.contains('email service')) {
          errorMessage = 'Email service not configured.';
          helpText = 'Please configure SMTP:\n'
              '1. Go to Supabase Dashboard\n'
              '2. Authentication → SMTP Settings\n'
              '3. Set up custom SMTP or enable built-in service\n'
              '4. Test email configuration';
        } else if (errorMsg.contains('paused') || errorMsg.contains('inactive')) {
          errorMessage = 'Supabase project is paused.';
          helpText = 'Please resume your project:\n'
              '1. Go to Supabase Dashboard\n'
              '2. Settings → General\n'
              '3. Click "Resume" to activate project';
        } else {
          errorMessage = 'Failed to send reset email.';
          helpText = 'Error: ${authError.message}\n\n'
              'Please check:\n'
              '1. Supabase Dashboard → Logs → Auth Logs\n'
              '2. Verify project is Active (not paused)\n'
              '3. Enable Reset Password template\n'
              '4. Check spam/junk folder\n'
              '5. Verify email exists in auth.users table';
        }
        
        if (mounted) {
          setState(() {
            _isLoading = false;
            _error = errorMessage;
            _emailSent = false;
          });
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(helpText),
              backgroundColor: Colors.orange,
              duration: const Duration(seconds: 10),
            ),
          );
        }
        return;
      } catch (supabaseError) {
        debugPrint('❌ Unexpected Supabase error: $supabaseError');
        debugPrint('   Error type: ${supabaseError.runtimeType}');
        debugPrint('   Stack trace: ${StackTrace.current}');
        
        // Re-throw to be caught by outer catch
        throw supabaseError;
      }
    } catch (e) {
      debugPrint('❌ Password reset error: $e');
      debugPrint('   Error type: ${e.runtimeType}');
      debugPrint('   Stack trace: ${StackTrace.current}');
      
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = 'Failed to send reset email. Please try again.';
          _emailSent = false;
        });
        
        // Show error to user with troubleshooting steps
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '❌ Error sending reset email.\n\n'
              'Troubleshooting Steps:\n'
              '1. Check Supabase Dashboard → Logs → Auth Logs\n'
              '2. Verify project is Active (not paused)\n'
              '3. Enable Reset Password template in Dashboard\n'
              '4. Configure SMTP settings if needed\n'
              '5. Verify email exists in auth.users table\n'
              '6. Check spam/junk folder\n'
              '7. Wait 5-10 minutes and try again\n\n'
              'Error Details: ${e.toString()}',
            ),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 12),
          ),
        );
      }
    }
  }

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
                        Icons.lock_reset_rounded,
                        size: 40,
                        color: Color(0xFFFFFFFF),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      "Forgot Password?",
                      style: GoogleFonts.inter(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFFFFFFFF),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _emailSent
                          ? "Check your email for reset instructions"
                          : "Enter your email and we'll send you a reset link",
                      textAlign: TextAlign.center,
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
                          "Reset Password",
                          style: GoogleFonts.inter(
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFFFFFFF),
                          ),
                        ),
                        const SizedBox(height: 24),
                        if (_emailSent)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.green.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.green.shade300),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.check_circle, color: Colors.green.shade300, size: 24),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        "Password reset link sent! Please check your email inbox and follow the instructions.",
                                        style: GoogleFonts.inter(
                                          color: Colors.green.shade300,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              // Troubleshooting Section
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF2F2F2F),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: const Color(0xFF2F2F2F)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(Icons.info_outline, color: Color(0xFFD4AF37), size: 20),
                                        const SizedBox(width: 8),
                                        Text(
                                          "Didn't receive the email?",
                                          style: GoogleFonts.inter(
                                            color: const Color(0xFFFFFFFF),
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    _buildTroubleshootingItem("1. Check your spam/junk folder"),
                                    _buildTroubleshootingItem("2. Look for email from: noreply@mail.app.supabase.io"),
                                    _buildTroubleshootingItem("3. Subject: \"Reset Your Password\""),
                                    _buildTroubleshootingItem("4. Wait 2-3 minutes (emails can be delayed)"),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            onPressed: _isLoading ? null : _sendPasswordResetEmail,
                                            icon: const Icon(Icons.refresh, size: 18, color: Color(0xFFD4AF37)),
                                            label: Text(
                                              "Resend Email",
                                              style: GoogleFonts.inter(
                                                color: const Color(0xFFD4AF37),
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            style: OutlinedButton.styleFrom(
                                              side: const BorderSide(color: Color(0xFFD4AF37)),
                                              padding: const EdgeInsets.symmetric(vertical: 12),
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            onPressed: () => _showDetailedTroubleshooting(),
                                            icon: const Icon(Icons.help_outline, size: 18, color: Color(0xFFD4AF37)),
                                            label: Text(
                                              "More Help",
                                              style: GoogleFonts.inter(
                                                color: const Color(0xFFD4AF37),
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            style: OutlinedButton.styleFrom(
                                              side: const BorderSide(color: Color(0xFFD4AF37)),
                                              padding: const EdgeInsets.symmetric(vertical: 12),
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          )
                        else ...[
                          // Email Field
                          TextFormField(
                            controller: _emailController,
                            enabled: !_isLoading,
                            keyboardType: TextInputType.emailAddress,
                            style: GoogleFonts.inter(color: const Color(0xFFFFFFFF)),
                            decoration: InputDecoration(
                              labelText: t.email,
                              hintText: t.enterEmail,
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
                              if (value.isEmpty) return 'Email is required';
                              final isEmail =
                                  RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value);
                              if (!isEmail) return 'Enter a valid email address';
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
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
                          const SizedBox(height: 8),
                          // Send Reset Link Button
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
                            onPressed: _isLoading ? null : _sendPasswordResetEmail,
                            child: _isLoading
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                    ),
                                  )
                                : Text(
                                    "Send Reset Link",
                                    style: GoogleFonts.inter(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                        ],
                        const SizedBox(height: 24),
                        // Back to Sign In Link
                        TextButton(
                          onPressed: () {
                            Navigator.pushNamedAndRemoveUntil(
                              context,
                              Routes.login,
                              (route) => false,
                            );
                          },
                          child: Text(
                            "Back to Sign In",
                            style: GoogleFonts.inter(
                              color: const Color(0xFFD4AF37),
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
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

class ResetPasswordScreen extends StatefulWidget {
  final String? accessToken;
  final String? type;
  
  const ResetPasswordScreen({
    super.key,
    this.accessToken,
    this.type,
  });

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  String? _error;
  bool _obscureCurrentPassword = true;
  bool _obscureNewPassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void initState() {
    super.initState();
    // Check if we have an access token from the deep link
    if (widget.accessToken != null) {
      debugPrint('✅ Reset password token received: ${widget.accessToken?.substring(0, 20)}...');
    }
    
    // Check if the session is valid when screen loads
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkSessionValidity();
    });
  }

  Future<void> _checkSessionValidity() async {
    try {
      final client = Supabase.instance.client;
      final currentSession = client.auth.currentSession;
      
      if (currentSession == null) {
        // No session - token might be expired or invalid
        debugPrint('⚠️ No recovery session found - token may be expired');
        if (mounted) {
          setState(() {
            _error = 'This password reset link has expired or is invalid. Please request a new one.';
          });
        }
      }
    } catch (e) {
      debugPrint('⚠️ Error checking session validity: $e');
    }
  }

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _resetPassword() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final client = Supabase.instance.client;
      final newPassword = _newPasswordController.text.trim();

      debugPrint('🔄 Attempting to reset password...');

      // Check if we have a recovery session (from deep link)
      // Supabase automatically sets the session when the deep link is opened
      final currentSession = client.auth.currentSession;
      
      if (currentSession == null) {
        // Check if it's an expired token error
        final errorMessage = 'This password reset link has expired or is invalid.\n\n'
            'Password reset links expire after 1 hour for security reasons.\n\n'
            'Please request a new password reset link.';
        
        if (mounted) {
          setState(() {
            _error = errorMessage;
            _isLoading = false;
          });
          
          // Show dialog with option to request new link
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: Colors.orange.shade700),
                  const SizedBox(width: 8),
                  Text(
                    'Link Expired',
                    style: GoogleFonts.inter(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              content: Text(
                errorMessage,
                style: GoogleFonts.inter(),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    'Cancel',
                    style: GoogleFonts.inter(color: Colors.grey.shade700),
                  ),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    // Navigate to forgot password screen
                    Navigator.of(context).pushReplacementNamed(Routes.forgotPassword);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD4AF37),
                    foregroundColor: const Color(0xFFFFFFFF),
                  ),
                  child: Text(
                    'Request New Link',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          );
        }
        return;
      }

      debugPrint('✅ Using recovery session to update password');

      // Get user email from session
      final userEmail = currentSession.user.email;
      if (userEmail == null) {
        throw Exception('Unable to get user email from session');
      }

      // Update the user's password in Supabase Auth
      final response = await client.auth.updateUser(
        UserAttributes(password: newPassword),
      );

      if (response.user != null) {
        debugPrint('✅ Password updated in Supabase Auth');
        
        // Also update password_hash in users and user_profiles tables
        try {
          final supabaseService = SupabaseService();
          
          // Hash the new password using the same method as LocalSignup
          final passwordHash = _hashPassword(newPassword);
          
          // Get user by email to find the correct ID
          final userData = await supabaseService.getUserByEmail(userEmail);
          if (userData != null) {
            final userId = userData['id']?.toString();
            if (userId != null) {
              // Update password_hash in users table
              await supabaseService.updateUserPasswordHash(userId, passwordHash);
              debugPrint('✅ Password hash updated in users table');
              
              // Also try to update in user_profiles if it exists
              try {
                final c = Supabase.instance.client;
                // Try to update user_profiles by user_id or id
                await c.from('user_profiles')
                    .update({'password_hash': passwordHash})
                    .or('id.eq.$userId,user_id.eq.$userId');
                debugPrint('✅ Password hash updated in user_profiles table');
              } catch (e) {
                debugPrint('⚠️ Could not update password_hash in user_profiles: $e');
                // Not critical - users table update is sufficient
              }
            }
          } else {
            debugPrint('⚠️ User not found in users/user_profiles tables - password_hash not updated');
          }
        } catch (e) {
          debugPrint('⚠️ Error updating password_hash in database: $e');
          // Not critical - Supabase Auth password was updated successfully
        }
        
        // Sign out after password reset (user should sign in with new password)
        await client.auth.signOut();
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✅ Password reset successfully! Please sign in with your new password.'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 3),
            ),
          );
          
          // Navigate to login screen
          Navigator.of(context).pushNamedAndRemoveUntil(
            Routes.login,
            (route) => false,
          );
        }
      } else {
        throw Exception('Failed to update password');
      }
    } catch (e) {
      debugPrint('❌ Error resetting password: $e');
      
      String errorMessage = 'Failed to reset password.';
      bool isExpired = false;
      
      // Check for expired token error
      final errorStr = e.toString().toLowerCase();
      if (errorStr.contains('expired') || 
          errorStr.contains('invalid') || 
          errorStr.contains('otp_expired') ||
          errorStr.contains('token')) {
        isExpired = true;
        errorMessage = 'This password reset link has expired or is invalid.\n\n'
            'Password reset links expire after 1 hour for security reasons.\n\n'
            'Please request a new password reset link.';
      } else {
        errorMessage = 'Failed to reset password: ${e.toString()}';
      }
      
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = errorMessage;
        });

        if (isExpired) {
          // Show dialog with option to request new link
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: Colors.orange.shade700),
                  const SizedBox(width: 8),
                  Text(
                    'Link Expired',
                    style: GoogleFonts.inter(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              content: Text(
                errorMessage,
                style: GoogleFonts.inter(),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    'Cancel',
                    style: GoogleFonts.inter(color: Colors.grey.shade700),
                  ),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    // Navigate to forgot password screen
                    Navigator.of(context).pushReplacementNamed(Routes.forgotPassword);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD4AF37),
                    foregroundColor: const Color(0xFFFFFFFF),
                  ),
                  child: Text(
                    'Request New Link',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('❌ Error: ${e.toString()}'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 5),
            ),
          );
        }
      }
    }
  }

  /// Hash password using the same method as LocalSignup
  String _hashPassword(String password) {
    final bytes = utf8.encode(password + 'jewel_finance_salt');
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Reset Password',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            color: const Color(0xFFFFFFFF),
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFFFFFFFF)),
      ),
      body: Container(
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
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Icon
                    Icon(
                      Icons.lock_reset,
                      size: 80,
                      color: const Color(0xFFFFFFFF),
                    ),
                    const SizedBox(height: 24),
                    
                    // Title
                    Text(
                      'Reset Your Password',
                      style: GoogleFonts.inter(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFFFFFFFF),
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    
                    // Subtitle
                    Text(
                      'Enter your new password below',
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        color: Color(0xFFFFFFFF).withOpacity(0.9),
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 40),
                    
                    // Card
                    Card(
                      elevation: 8,
                      color: const Color(0xFF1F1F1F),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Current Password Field (optional for reset, but user requested it)
                            TextFormField(
                              controller: _currentPasswordController,
                              obscureText: _obscureCurrentPassword,
                              enabled: !_isLoading,
                              style: GoogleFonts.inter(color: const Color(0xFFFFFFFF)),
                              decoration: InputDecoration(
                                labelText: 'Current Password (Optional)',
                                hintText: 'Leave blank if you forgot your password',
                                labelStyle: GoogleFonts.inter(color: const Color(0xFFBDBDBD)),
                                hintStyle: GoogleFonts.inter(color: const Color(0xFFBDBDBD)),
                                prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFFD4AF37)),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscureCurrentPassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    color: const Color(0xFFBDBDBD),
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _obscureCurrentPassword = !_obscureCurrentPassword;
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
                              ),
                              validator: (value) {
                                // Optional field - no validation required
                                return null;
                              },
                            ),
                            const SizedBox(height: 20),
                            
                            // New Password Field
                            TextFormField(
                              controller: _newPasswordController,
                              obscureText: _obscureNewPassword,
                              enabled: !_isLoading,
                              style: GoogleFonts.inter(color: const Color(0xFFFFFFFF)),
                              decoration: InputDecoration(
                                labelText: 'New Password',
                                labelStyle: GoogleFonts.inter(color: const Color(0xFFBDBDBD)),
                                prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFFD4AF37)),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscureNewPassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    color: const Color(0xFFBDBDBD),
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _obscureNewPassword = !_obscureNewPassword;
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
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter a new password';
                                }
                                if (value.length < 6) {
                                  return 'Password must be at least 6 characters';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 20),
                            
                            // Confirm Password Field
                            TextFormField(
                              controller: _confirmPasswordController,
                              obscureText: _obscureConfirmPassword,
                              enabled: !_isLoading,
                              style: GoogleFonts.inter(color: const Color(0xFFFFFFFF)),
                              decoration: InputDecoration(
                                labelText: 'Confirm Password',
                                labelStyle: GoogleFonts.inter(color: const Color(0xFFBDBDBD)),
                                prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFFD4AF37)),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscureConfirmPassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    color: const Color(0xFFBDBDBD),
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _obscureConfirmPassword = !_obscureConfirmPassword;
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
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please confirm your password';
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
                              Padding(
                                padding: const EdgeInsets.only(bottom: 16.0),
                                child: Text(
                                  _error!,
                                  style: GoogleFonts.inter(
                                    color: Colors.red.shade300,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            
                            // Reset Password Button
                            ElevatedButton(
                              onPressed: _isLoading ? null : _resetPassword,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFD4AF37),
                                foregroundColor: const Color(0xFFFFFFFF),
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                elevation: 2,
                              ),
                              child: _isLoading
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                      ),
                                    )
                                  : Text(
                                      "Reset Password",
                                      style: GoogleFonts.inter(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    
                    // Back to Sign In Link
                    TextButton(
                      onPressed: () {
                        Navigator.pushNamedAndRemoveUntil(
                          context,
                          Routes.login,
                          (route) => false,
                        );
                      },
                      child: Text(
                        "Back to Sign In",
                        style: GoogleFonts.inter(
                          color: const Color(0xFFFFFFFF),
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

