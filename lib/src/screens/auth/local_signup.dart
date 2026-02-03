import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:uuid/uuid.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../data/supabase_service.dart';

/// Local signup that stores users locally first, then syncs to Supabase
class LocalSignup {
  static const String _usersKey = 'local_users';
  static const String _currentUserKey = 'current_user';

  /// Sign up user directly to Supabase
  static Future<SignupResult> signUpUser({
    required String email,
    required String password,
    required String fullName,
    String? phone,
    String role = 'user',
  }) async {
    try {
      // Validate inputs
      if (!_isValidEmail(email)) {
        return SignupResult.error('Please enter a valid email address.');
      }

      if (!_isValidPassword(password)) {
        return SignupResult.error('Password must be at least 6 characters long.');
      }

      // Check if Supabase is configured and reachable
      final supabaseService = SupabaseService();
      if (!supabaseService.isConfigured) {
        return SignupResult.error('Supabase is not configured. Please check your Supabase URL and API key in main.dart');
      }

      // Check if email already exists in Supabase (case-insensitive)
      Map<String, dynamic>? existingUser;
      try {
        existingUser = await supabaseService.getUserByEmail(email);
      } catch (e) {
        final errorString = e.toString().toLowerCase();
        if (errorString.contains('host lookup') || 
            errorString.contains('no address associated') ||
            errorString.contains('failed host lookup') ||
            errorString.contains('socketexception')) {
          return SignupResult.error('Cannot connect to Supabase. Please check:\n1. Your internet connection\n2. Supabase project URL and API key\n3. If your Supabase project is active');
        }
        // If it's another error, continue with signup attempt
        debugPrint('Error checking existing user: $e');
      }
      
      if (existingUser != null) {
        return SignupResult.error('Email already registered. Please sign in instead.');
      }

      // Normalize email
      final normalizedEmail = email.toLowerCase();
      
      // STEP 1: Create user in auth.users using Supabase Auth (required for password reset)
      // This enables password reset functionality
      debugPrint('📝 Creating user in auth.users via Supabase Auth...');
      final client = Supabase.instance.client;
      String authUserId;
      
      try {
        // Use Supabase Auth signUp to create user in auth.users
        final response = await client.auth.signUp(
          email: normalizedEmail,
          password: password,
          data: {
            'full_name': fullName,
            'phone': phone,
            'role': role,
          },
        );
        
        if (response.user == null) {
          debugPrint('❌ Supabase Auth signUp returned null user');
          return SignupResult.error('Failed to create account. Please try again.');
        }
        
        authUserId = response.user!.id;
        debugPrint('✅ User created in auth.users: $authUserId');
        debugPrint('✅ Email: ${response.user!.email}');
        
        // Note: User might need to confirm email if email confirmation is enabled
        if (response.session == null) {
          debugPrint('⚠️ No session created - email confirmation may be required');
        }
      } catch (authError) {
        debugPrint('❌ Error creating user in auth.users: $authError');
        final errorString = authError.toString().toLowerCase();
        
        if (errorString.contains('user already registered') || 
            errorString.contains('already exists')) {
          return SignupResult.error('Email already registered. Please sign in instead.');
        } else if (errorString.contains('host lookup') || 
            errorString.contains('no address associated') ||
            errorString.contains('failed host lookup') ||
            errorString.contains('socketexception')) {
          return SignupResult.error('Cannot connect to Supabase. Please check:\n1. Your internet connection\n2. Supabase project URL and API key in main.dart\n3. If your Supabase project is active (not paused)');
        } else {
          return SignupResult.error('Failed to create account: ${authError.toString()}');
        }
      }
      
      // STEP 2: Create user in users table for app-specific data
      // Use authUserId from auth.users as the ID to keep them linked
      final userId = authUserId; // Use auth.users ID
      final hashedPassword = _hashPassword(password); // Keep for local session
      
      try {
        debugPrint('📝 Creating user in users table...');
        await supabaseService.createUser(
          id: userId,
          email: normalizedEmail,
          role: role,
          fullName: fullName,
          phone: phone,
          passwordHash: hashedPassword, // Save password hash for local session
        );
        debugPrint('✅ User created in users table: $userId');
      } catch (e) {
        debugPrint('⚠️ Error creating user in users table: $e');
        // Don't fail completely - user exists in auth.users which is most important
        // The users table entry can be created later if needed
        final errorString = e.toString().toLowerCase();
        if (errorString.contains('duplicate') || errorString.contains('unique')) {
          debugPrint('⚠️ User already exists in users table, continuing...');
        } else {
          debugPrint('⚠️ Could not create user in users table, but user exists in auth.users');
        }
      }
      
      // STEP 3: Create user in user_profiles table
      // This is the main user data table used throughout the app
      try {
        debugPrint('📝 Creating user in user_profiles table...');
        debugPrint('   Full Name: $fullName');
        debugPrint('   Phone: $phone');
        final client = Supabase.instance.client;
        
        // Normalize phone number to digits only for consistent storage
        String? normalizedPhone;
        if (phone != null && phone.isNotEmpty) {
          normalizedPhone = phone.replaceAll(RegExp(r'\D'), '');
          debugPrint('   Normalized Phone: $normalizedPhone');
        } else {
          debugPrint('⚠️ WARNING: Phone number is empty or null!');
        }
        
        final userProfileData = {
          'id': userId, // Use same ID as auth.users to keep them linked
          'email': normalizedEmail,
          'role': role,
          'full_name': fullName,
          'phone': normalizedPhone,
          'is_active': true,
          'created_at': DateTime.now().toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
        };
        
        debugPrint('📦 Inserting user profile data: $userProfileData');
        await client.from('user_profiles').insert(userProfileData);
        debugPrint('✅ User created in user_profiles table: $userId');
        debugPrint('   ✅ Name saved: $fullName');
        debugPrint('   ✅ Phone saved: $normalizedPhone');
      } catch (e) {
        debugPrint('❌ ERROR creating user in user_profiles table: $e');
        debugPrint('   This is a critical error - name and phone may not be saved!');
        
        final errorString = e.toString().toLowerCase();
        if (errorString.contains('duplicate') || errorString.contains('unique')) {
          debugPrint('⚠️ User already exists in user_profiles table, attempting update...');
          // Try to update instead of insert
          try {
            final client = Supabase.instance.client;
            String? normalizedPhone;
            if (phone != null && phone.isNotEmpty) {
              normalizedPhone = phone.replaceAll(RegExp(r'\D'), '');
            }
            await client.from('user_profiles')
                .update({
                  'full_name': fullName,
                  'phone': normalizedPhone,
                  'email': normalizedEmail,
                  'updated_at': DateTime.now().toIso8601String(),
                })
                .eq('id', userId);
            debugPrint('✅ Updated existing user profile with name and phone');
          } catch (updateError) {
            debugPrint('❌ Failed to update user profile: $updateError');
            // Re-throw the original error so user knows signup partially failed
            throw Exception('Failed to save profile information. User account created but name/phone may not be saved. Error: $e');
          }
        } else if (errorString.contains('row-level security') || errorString.contains('rls')) {
          throw Exception('RLS Policy Error: Cannot save name and phone number. Please run FIX_USER_PROFILES_RLS.sql in Supabase SQL Editor. Error: $e');
        } else {
          // Re-throw critical errors so user is notified
          throw Exception('Failed to save profile information. User account created but name/phone may not be saved. Error: $e');
        }
      }

      // Store only session data locally (reuse the already hashed password)
      final sessionUser = {
        'id': userId,
        'email': normalizedEmail,
        'password_hash': hashedPassword, // Reuse the hash created above
        'role': role,
        'full_name': fullName,
        'phone': phone,
        'is_first_login': true,
        'is_active': true,
        'created_at': DateTime.now().toIso8601String(),
        'is_supabase_user': true, // Mark as Supabase user
      };

      // Set current user session only (don't add to users list)
      await _setCurrentUser(sessionUser);
      
      debugPrint('User created in Supabase: $email');
      debugPrint('Session data stored locally for: $email');

      return SignupResult.success('Account created successfully!', userId);
      
    } catch (e) {
      debugPrint('Supabase signup error: $e');
      return SignupResult.error('Signup failed: ${e.toString()}');
    }
  }

  /// Sign in user (check both local and Supabase)
  static Future<SignupResult> signInUser({
    required String email, // can be email or phone
    required String password,
  }) async {
    try {
      debugPrint('Attempting to sign in user: $email');
      
      // Check if Supabase is configured and reachable
      final supabaseService = SupabaseService();
      if (!supabaseService.isConfigured) {
        return SignupResult.error('Supabase is not configured. Please check your Supabase URL and API key in main.dart');
      }

      // Support login via email or phone number
      // IMPORTANT: Always force refresh to get latest password hash
      Map<String, dynamic>? supabaseUser;
      String normalizedEmail = '';
      try {
        if (email.contains('@')) {
          normalizedEmail = email.toLowerCase();
          debugPrint('Checking Supabase for user by email: $normalizedEmail (FORCING FRESH DATA)');
          supabaseUser = await supabaseService.getUserByEmail(normalizedEmail, forceRefresh: true);
        } else {
          // Try phone number lookup first
          final phoneDigits = email.replaceAll(RegExp(r'\D'), '');
          debugPrint('Checking Supabase for user by phone: $phoneDigits');
          supabaseUser = await supabaseService.getUserByPhone(phoneDigits);
          
          // If phone lookup fails, try as email (in case user entered email without @)
          if (supabaseUser == null && phoneDigits.length >= 6) {
            debugPrint('⚠️ Phone lookup failed, trying as email (without @): $email');
            normalizedEmail = email.toLowerCase();
            supabaseUser = await supabaseService.getUserByEmail(normalizedEmail, forceRefresh: true);
          }
          
          normalizedEmail = (supabaseUser?['email'] ?? '').toString();
        }
      } catch (e) {
        final errorString = e.toString().toLowerCase();
        if (errorString.contains('host lookup') || 
            errorString.contains('no address associated') ||
            errorString.contains('failed host lookup') ||
            errorString.contains('socketexception')) {
          return SignupResult.error('Cannot connect to Supabase. Please check:\n1. Your internet connection\n2. Supabase project URL and API key\n3. If your Supabase project is active');
        }
        debugPrint('Error fetching user from Supabase: $e');
        return SignupResult.error('Error connecting to server. Please try again later.');
      }
      
      if (supabaseUser == null) {
        debugPrint('User not found in Supabase: $email');
        return SignupResult.error('User not found. Please sign up first.');
      }

      debugPrint('User found in Supabase: ${supabaseUser['full_name']}');

      // Gate login by active status controlled by Super Admin
      if ((supabaseUser['is_active'] ?? true) == false) {
        debugPrint('Login blocked: account is inactive');
        return SignupResult.error('Your account has been deactivated by the Super Admin.');
      }
      
      // Create session data for this user (don't store in users list)
      final hashedPassword = _hashPassword(password);
      final user = {
        'id': supabaseUser['id'],
        'email': normalizedEmail, // for session
        'password_hash': hashedPassword,
        'role': supabaseUser['role'],
        'full_name': supabaseUser['full_name'],
        'phone': supabaseUser['phone'],
        // Carry forward server-side first login flag for redirect logic
        'is_first_login': supabaseUser['is_first_login'] ?? false,
        'is_active': supabaseUser['is_active'] ?? true,
        'created_at': supabaseUser['created_at'],
        'is_supabase_user': true,
      };

      debugPrint('User found: ${user['full_name']}');
      
      // Get stored password hash from Supabase user
      final storedPasswordHash = supabaseUser['password_hash']?.toString();
      
      // Handle existing users who don't have password_hash (created before password hashing was added)
      if (storedPasswordHash == null || storedPasswordHash.isEmpty) {
        debugPrint('⚠️ No password hash found in Supabase for user: $email');
        debugPrint('ℹ️ This user was created before password hashing was implemented');
        debugPrint('ℹ️ Setting password on first login...');
        
        // For existing users without password_hash, update their password_hash with the provided password
        // This allows them to set their password on first login after migration
        try {
          // Update the user's password_hash in Supabase with the provided password
          final supabaseService = SupabaseService();
          await supabaseService.updateUserPasswordHash(
            supabaseUser['id'].toString(),
            hashedPassword,
          );
          
          debugPrint('✅ Password hash set for existing user: $email');
          debugPrint('ℹ️ User can now login with this password in future');
        } catch (e) {
          debugPrint('❌ Error setting password hash: $e');
          final errorString = e.toString().toLowerCase();
          if (errorString.contains('permission') || errorString.contains('denied')) {
            return SignupResult.error('Cannot update password. Please contact support to reset your password.');
          }
          return SignupResult.error('Account setup incomplete. Please contact support.');
        }
      } else {
        // Normal password verification for users with password_hash
        // Compare password hashes
        debugPrint('Password hash comparison: stored=${storedPasswordHash.substring(0, 20)}... vs computed=${hashedPassword.substring(0, 20)}...');
        
        if (storedPasswordHash != hashedPassword) {
          debugPrint('❌ Password mismatch');
          return SignupResult.error('Invalid password. Please try again.');
        }
        
        debugPrint('✅ Password verified successfully');
      }

      // Update last login
      user['last_login'] = DateTime.now().toIso8601String();

      // Set as current user (session only)
      await _setCurrentUser(user);

      debugPrint('Sign in successful for: ${user['full_name']}');
      return SignupResult.success('Signed in successfully!', user['id']);
      
    } catch (e) {
      debugPrint('Sign in error: $e');
      return SignupResult.error('Sign in failed: ${e.toString()}');
    }
  }

  /// Get current user
  static Future<Map<String, dynamic>?> getCurrentUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userJson = prefs.getString(_currentUserKey);
      if (userJson != null) {
        return jsonDecode(userJson);
      }
      return null;
    } catch (e) {
      debugPrint('Error getting current user: $e');
      return null;
    }
  }

  /// Get user by ID
  static Future<Map<String, dynamic>?> getUserById(String userId) async {
    try {
      final users = await _getLocalUsers();
      final user = users.firstWhere(
        (u) => u['id'] == userId,
        orElse: () => {},
      );
      return user.isEmpty ? null : user;
    } catch (e) {
      debugPrint('Error getting user by ID: $e');
      return null;
    }
  }

  /// Sign out user
  static Future<void> signOut() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_currentUserKey);
    } catch (e) {
      debugPrint('Error signing out: $e');
    }
  }

  /// Check if email exists locally
  static Future<bool> isEmailRegistered(String email) async {
    try {
      final users = await _getLocalUsers();
      return users.any((user) => user['email'] == email);
    } catch (e) {
      debugPrint('Error checking email: $e');
      return false;
    }
  }

  /// Get all local users
  static Future<List<Map<String, dynamic>>> _getLocalUsers() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final usersJson = prefs.getString(_usersKey);
      if (usersJson != null) {
        final List<dynamic> usersList = jsonDecode(usersJson);
        return usersList.cast<Map<String, dynamic>>();
      }
      return [];
    } catch (e) {
      debugPrint('Error getting local users: $e');
      return [];
    }
  }

  /// Save local users
  static Future<void> _saveLocalUsers(List<Map<String, dynamic>> users) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final usersJson = jsonEncode(users);
      await prefs.setString(_usersKey, usersJson);
    } catch (e) {
      debugPrint('Error saving local users: $e');
    }
  }

  /// Set current user
  static Future<void> _setCurrentUser(Map<String, dynamic> user) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userJson = jsonEncode(user);
      await prefs.setString(_currentUserKey, userJson);
    } catch (e) {
      debugPrint('Error setting current user: $e');
    }
  }

  /// Update current user session (public method)
  static Future<void> updateCurrentUser(Map<String, dynamic> user) async {
    await _setCurrentUser(user);
  }

  /// Sync user to Supabase in background
  static Future<void> _syncToSupabase(Map<String, dynamic> user) async {
    try {
      // This will run in background and won't block the signup
      // We'll implement this later when Supabase is working
      debugPrint('Syncing user to Supabase: ${user['email']}');
      
      // For now, just log that we would sync
      // In the future, we can implement actual Supabase sync here
      
    } catch (e) {
      debugPrint('Error syncing to Supabase: $e');
      // Don't throw error - this is background operation
    }
  }

  /// Generate unique user ID using UUID
  static String _generateUserId(String email) {
    const uuid = Uuid();
    return uuid.v4(); // Generate proper UUID
  }

  /// Migrate existing user ID to UUID format if needed
  static String migrateUserIdIfNeeded(String existingId) {
    if (_isValidUuid(existingId)) {
      return existingId; // Already a valid UUID
    }
    const uuid = Uuid();
    return uuid.v4(); // Generate new UUID for old format IDs
  }

  /// Check if string is a valid UUID
  static bool _isValidUuid(String uuid) {
    final uuidRegex = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$', caseSensitive: false);
    return uuidRegex.hasMatch(uuid);
  }

  /// Hash password
  static String _hashPassword(String password) {
    final bytes = utf8.encode(password + 'jewel_finance_salt');
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  /// Validate email format
  static bool _isValidEmail(String email) {
    return RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(email);
  }

  /// Validate password strength
  static bool _isValidPassword(String password) {
    return password.length >= 6;
  }

  /// Get all users (for admin purposes) - now from Supabase
  static Future<List<Map<String, dynamic>>> getAllUsers() async {
    try {
      final supabaseService = SupabaseService();
      return await supabaseService.getAllUsers();
    } catch (e) {
      debugPrint('Error fetching users from Supabase: $e');
      return [];
    }
  }

  /// Clear all local users from storage
  static Future<void> clearAllLocalUsers() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_usersKey);
      await prefs.remove(_currentUserKey);
      debugPrint('All local users cleared from storage');
    } catch (e) {
      debugPrint('Error clearing local users: $e');
    }
  }

  /// Clear only session data (keep users but clear current session)
  static Future<void> clearSessionData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_currentUserKey);
      debugPrint('Session data cleared');
    } catch (e) {
      debugPrint('Error clearing session data: $e');
    }
  }

  /// Migrate all local users to Supabase
  static Future<MigrationResult> migrateLocalUsersToSupabase() async {
    try {
      debugPrint('Starting migration of local users to Supabase...');
      
      final localUsers = await _getLocalUsers();
      final supabaseService = SupabaseService();
      int successCount = 0;
      int errorCount = 0;
      List<String> errors = [];

      for (final user in localUsers) {
        try {
          // Check if user already exists in Supabase
          final existingUser = await supabaseService.getUserByEmail(user['email']);
          if (existingUser != null) {
            debugPrint('User ${user['email']} already exists in Supabase, skipping...');
            continue;
          }

          // Create user in Supabase
          await supabaseService.createUser(
            id: user['id'],
            email: user['email'],
            role: user['role'] ?? 'user',
            fullName: user['full_name'] ?? '',
            phone: user['phone'],
            address: user['address'],
          );

          // Mark user as migrated
          user['is_migrated'] = true;
          user['migrated_at'] = DateTime.now().toIso8601String();
          
          successCount++;
          debugPrint('Successfully migrated user: ${user['email']}');
          
        } catch (e) {
          errorCount++;
          final errorMsg = 'Failed to migrate ${user['email']}: $e';
          errors.add(errorMsg);
          debugPrint(errorMsg);
        }
      }

      // Save updated local users with migration flags
      await _saveLocalUsers(localUsers);

      debugPrint('Migration completed. Success: $successCount, Errors: $errorCount');
      
      return MigrationResult(
        success: errorCount == 0,
        successCount: successCount,
        errorCount: errorCount,
        errors: errors,
      );
      
    } catch (e) {
      debugPrint('Migration error: $e');
      return MigrationResult(
        success: false,
        successCount: 0,
        errorCount: 1,
        errors: ['Migration failed: $e'],
      );
    }
  }

  /// Update user profile
  static Future<bool> updateUserProfile({
    required String userId,
    String? fullName,
    String? phone,
    String? address,
  }) async {
    try {
      final users = await _getLocalUsers();
      final userIndex = users.indexWhere((u) => u['id'] == userId);
      
      if (userIndex == -1) return false;
      
      if (fullName != null) users[userIndex]['full_name'] = fullName;
      if (phone != null) users[userIndex]['phone'] = phone;
      if (address != null) users[userIndex]['address'] = address;
      
      users[userIndex]['updated_at'] = DateTime.now().toIso8601String();
      
      await _saveLocalUsers(users);
      
      // Update current user if it's the same user
      final currentUser = await getCurrentUser();
      if (currentUser != null && currentUser['id'] == userId) {
        await _setCurrentUser(users[userIndex]);
      }
      
      return true;
    } catch (e) {
      debugPrint('Error updating user profile: $e');
      return false;
    }
  }

  /// Change password for a user
  static Future<bool> changePassword({
    required String userId,
    required String oldPassword,
    required String newPassword,
  }) async {
    try {
      final users = await _getLocalUsers();
      final userIndex = users.indexWhere((u) => u['id'] == userId);
      
      if (userIndex == -1) return false;
      
      // Verify old password
      final oldHash = _hashPassword(oldPassword);
      if (users[userIndex]['password_hash'] != oldHash) {
        debugPrint('Invalid old password for user: $userId');
        return false;
      }
      
      // Update password and set first login to false
      final newHash = _hashPassword(newPassword);
      users[userIndex]['password_hash'] = newHash;
      users[userIndex]['is_first_login'] = false; // Mark as no longer first login
      users[userIndex]['updated_at'] = DateTime.now().toIso8601String();
      
      await _saveLocalUsers(users);
      
      // Update current user if it's the same user
      final currentUser = await getCurrentUser();
      if (currentUser != null && currentUser['id'] == userId) {
        await _setCurrentUser(users[userIndex]);
      }
      
      debugPrint('Password changed successfully for user: $userId');
      return true;
    } catch (e) {
      debugPrint('Error changing password: $e');
      return false;
    }
  }
}

class SignupResult {
  final bool isSuccess;
  final String message;
  final String? userId;

  SignupResult._(this.isSuccess, this.message, this.userId);

  factory SignupResult.success(String message, [String? userId]) {
    return SignupResult._(true, message, userId);
  }

  factory SignupResult.error(String message) {
    return SignupResult._(false, message, null);
  }
}

class MigrationResult {
  final bool success;
  final int successCount;
  final int errorCount;
  final List<String> errors;

  MigrationResult({
    required this.success,
    required this.successCount,
    required this.errorCount,
    required this.errors,
  });
}
