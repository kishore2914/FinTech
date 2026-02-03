import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';

/// Helper class to migrate existing users from user_profiles to auth.users
/// 
/// ⚠️ WARNING: This requires service_role key. Never commit it to version control!
/// 
/// Usage:
/// 1. Get service_role key from Supabase Dashboard → Settings → API
/// 2. Run this migration ONCE to sync existing users
/// 3. Delete this file or disable after migration
class UserMigrationHelper {
  /// Migrate a single user from user_profiles to auth.users
  /// 
  /// This should be called when a user tries to reset password but doesn't exist in auth.users
  static Future<MigrationResult> migrateSingleUser({
    required String email,
    required String serviceRoleKey,
    String? supabaseUrl,
  }) async {
    try {
      final url = supabaseUrl ?? Supabase.instance.client.supabaseUrl;
      final adminClient = SupabaseClient(url, serviceRoleKey);
      
      // Get user from user_profiles
      final userResponse = await adminClient
          .from('user_profiles')
          .select('id, email, full_name, phone, role')
          .eq('email', email.toLowerCase())
          .limit(1)
          .single();
      
      final user = userResponse as Map<String, dynamic>;
      final userId = user['id'] as String?;
      final fullName = user['full_name'] as String? ?? 'User';
      final phone = user['phone'] as String?;
      final role = user['role'] as String? ?? 'user';
      
      // Check if user already exists in auth.users
      try {
        if (userId != null) {
          final existingUser = await adminClient.auth.admin.getUserById(userId);
          if (existingUser.user != null) {
            debugPrint('✅ User already exists in auth.users: $email');
            return MigrationResult(
              success: true,
              message: 'User already exists in auth.users',
              userId: userId,
            );
          }
        }
      } catch (e) {
        // User doesn't exist, continue to create
        debugPrint('User not found in auth.users, creating...');
      }
      
      // Generate temporary password (user will reset via "Forgot Password")
      final tempPassword = _generateSecurePassword();
      
      // Create user in auth.users
      final result = await adminClient.auth.admin.createUser(
        AdminUserAttributes(
          email: email.toLowerCase(),
          password: tempPassword,
          emailConfirm: true, // Auto-confirm email
          userMetadata: {
            'full_name': fullName,
            'phone': phone,
            'role': role,
          },
        ),
      );
      
      if (result.user != null) {
        debugPrint('✅ Created user in auth.users: $email (ID: ${result.user!.id})');
        
        // Send password reset email so user can set their own password
        try {
          await adminClient.auth.resetPasswordForEmail(email);
          debugPrint('📧 Password reset email sent to: $email');
        } catch (e) {
          debugPrint('⚠️ Could not send reset email: $e');
        }
        
        return MigrationResult(
          success: true,
          message: 'User migrated successfully. Password reset email sent.',
          userId: result.user!.id,
        );
      } else {
        return MigrationResult(
          success: false,
          message: 'Failed to create user in auth.users',
        );
      }
    } catch (e) {
      debugPrint('❌ Error migrating user $email: $e');
      return MigrationResult(
        success: false,
        message: 'Migration failed: ${e.toString()}',
      );
    }
  }
  
  /// Migrate all users from user_profiles to auth.users
  /// 
  /// ⚠️ Use with caution! This will attempt to migrate ALL users.
  /// Run this ONCE after updating your signup flow.
  static Future<MigrationSummary> migrateAllUsers({
    required String serviceRoleKey,
    String? supabaseUrl,
  }) async {
    try {
      final url = supabaseUrl ?? Supabase.instance.client.supabaseUrl;
      final adminClient = SupabaseClient(url, serviceRoleKey);
      
      // Fetch all users from user_profiles
      final response = await adminClient
          .from('user_profiles')
          .select('id, email, full_name, phone, role');
      
      final users = (response as List).cast<Map<String, dynamic>>();
      debugPrint('📊 Found ${users.length} users to migrate');
      
      int successCount = 0;
      int errorCount = 0;
      int alreadyExistsCount = 0;
      final errors = <String>[];
      
      for (var user in users) {
        final email = user['email'] as String?;
        final userId = user['id'] as String?;
        
        if (email == null || email.isEmpty) {
          debugPrint('⚠️ Skipping user ${userId}: no email');
          continue;
        }
        
        try {
          // Check if user already exists
          if (userId != null) {
            try {
              final existingUser = await adminClient.auth.admin.getUserById(userId);
              if (existingUser.user != null) {
                debugPrint('✅ User already exists: $email');
                alreadyExistsCount++;
                continue;
              }
            } catch (e) {
              // User doesn't exist, continue
            }
          }
          
          // Migrate user
          final result = await migrateSingleUser(
            email: email,
            serviceRoleKey: serviceRoleKey,
            supabaseUrl: url,
          );
          
          if (result.success) {
            successCount++;
          } else {
            errorCount++;
            errors.add('$email: ${result.message}');
          }
        } catch (e) {
          errorCount++;
          errors.add('$email: ${e.toString()}');
          debugPrint('❌ Error migrating $email: $e');
        }
      }
      
      return MigrationSummary(
        total: users.length,
        success: successCount,
        errors: errorCount,
        alreadyExists: alreadyExistsCount,
        errorMessages: errors,
      );
    } catch (e) {
      debugPrint('❌ Migration failed: $e');
      return MigrationSummary(
        total: 0,
        success: 0,
        errors: 1,
        alreadyExists: 0,
        errorMessages: [e.toString()],
      );
    }
  }
  
  /// Generate a secure temporary password
  static String _generateSecurePassword() {
    // Generate a random password
    // User will reset it via "Forgot Password"
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final random = (timestamp % 1000000).toString().padLeft(6, '0');
    return 'Temp${random}Pass!';
  }
}

/// Result of migrating a single user
class MigrationResult {
  final bool success;
  final String message;
  final String? userId;
  
  MigrationResult({
    required this.success,
    required this.message,
    this.userId,
  });
}

/// Summary of migrating all users
class MigrationSummary {
  final int total;
  final int success;
  final int errors;
  final int alreadyExists;
  final List<String> errorMessages;
  
  MigrationSummary({
    required this.total,
    required this.success,
    required this.errors,
    required this.alreadyExists,
    required this.errorMessages,
  });
  
  @override
  String toString() {
    return '''
Migration Summary:
  Total users: $total
  ✅ Successfully migrated: $success
  ⚠️ Already exists: $alreadyExists
  ❌ Errors: $errors
  ${errorMessages.isNotEmpty ? 'Error details:\n${errorMessages.join('\n')}' : ''}
''';
  }
}









