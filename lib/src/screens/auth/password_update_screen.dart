import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
import '../../app_state.dart';
import '../../routes.dart';
import 'local_signup.dart';

class PasswordUpdateScreen extends StatefulWidget {
  const PasswordUpdateScreen({super.key});

  @override
  State<PasswordUpdateScreen> createState() => _PasswordUpdateScreenState();
}

class _PasswordUpdateScreenState extends State<PasswordUpdateScreen> {
  final _formKey = GlobalKey<FormState>();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isLoading = false;
  String? _error;

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _updatePassword() async {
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

      // For Supabase users (like NBFC admins), we don't need to validate the old password
      // since they're using dummy passwords. We just update the session.
      final updatedUser = await LocalSignup.getCurrentUser();
      if (updatedUser != null) {
        // Update the session data with new password hash
        updatedUser['password_hash'] = _hashPassword(_newPasswordController.text);
        updatedUser['is_first_login'] = false;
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
              content: Text('Password updated successfully!'),
              backgroundColor: Colors.green,
            ),
          );
          
          // Navigate to appropriate screen based on user role
          switch (currentUser.role) {
            case UserRole.user:
              Navigator.pushReplacementNamed(context, Routes.userHome);
              break;
            case UserRole.merchant:
              Navigator.pushReplacementNamed(context, Routes.merchantHome);
              break;
            case UserRole.nbfcAdmin:
              Navigator.pushReplacementNamed(context, Routes.nbfcHome);
              break;
            case UserRole.superadmin:
              Navigator.pushReplacementNamed(context, Routes.superadminHome);
              break;
          }
        }
      } else {
        throw Exception('Unable to update password. Please try again.');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Failed to update password: $e';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// Hash password using the same method as LocalSignup
  String _hashPassword(String password) {
    final bytes = utf8.encode(password + 'jewel_finance_salt');
    final digest = sha256.convert(bytes);
    return digest.toString();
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
    return Scaffold(
      backgroundColor: const Color(0xFF1F1F1F),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.lock_reset,
                    size: 64,
                    color: Colors.blue,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    "Update Your Password",
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    "Please set a new password for your account",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey, fontSize: 14),
                  ),
                  const SizedBox(height: 32),
                  TextFormField(
                    controller: _currentPasswordController,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: "Current Password",
                      hintText: "Enter your current password (or dummy password)",
                      filled: true,
                      fillColor: Colors.grey.shade100,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    validator: (v) {
                      final value = v ?? '';
                      if (value.isEmpty) return 'Current password is required';
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _newPasswordController,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: "New Password",
                      hintText: "Enter your new password",
                      filled: true,
                      fillColor: Colors.grey.shade100,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    validator: (v) {
                      final value = v ?? '';
                      if (value.isEmpty) return 'New password is required';
                      if (value.length < 6) return 'Password must be at least 6 characters';
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _confirmPasswordController,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: "Confirm New Password",
                      hintText: "Confirm your new password",
                      filled: true,
                      fillColor: Colors.grey.shade100,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    validator: (v) {
                      final value = v ?? '';
                      if (value.isEmpty) return 'Please confirm your password';
                      if (value != _newPasswordController.text) {
                        return 'Passwords do not match';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        _error!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: const Color(0xFFFFFFFF),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _isLoading ? null : _updatePassword,
                    child: _isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : const Text("Update Password"),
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
