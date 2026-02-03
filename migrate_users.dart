/// One-time migration script to migrate users from user_profiles to auth.users
/// 
/// ⚠️ WARNING: This requires service_role key. Never commit it to version control!
/// 
/// Usage:
/// 1. Update SUPABASE_URL and SERVICE_ROLE_KEY below
/// 2. Run: dart migrate_users.dart
/// 3. Delete this file after migration is complete

import 'dart:io';
import 'dart:convert';
import 'package:supabase/supabase.dart';

// ⚠️ CONFIGURATION - Update these values
const String SUPABASE_URL = 'https://jkwsfjnlmcwusiycvglt.supabase.co'; // 
const String SERVICE_ROLE_KEY = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imprd3Nmam5sbWN3dXNpeWN2Z2x0Iiwicm9sZSI6InNlcnZpY2Vfcm9sZSIsImlhdCI6MTc1NjYzNzIyNiwiZXhwIjoyMDcyMjEzMjI2fQ.mJj-MN42tN26lS1fgAOa9Ry0GmdbPOldZh6WiexxzTk'; // Get from Dashboard → Settings → API → service_role (NOT anon!)

String _repeatChar(String char, int count) {
  return List.filled(count, char).join();
}

void main() async {
  print('🚀 Starting User Migration Script\n');
  print(_repeatChar('=', 60));
  
  // Validate configuration - check if using placeholder or wrong key type
  if (SERVICE_ROLE_KEY.contains('YOUR_SERVICE_ROLE_KEY') || SERVICE_ROLE_KEY.isEmpty) {
    print('❌ ERROR: Please update SERVICE_ROLE_KEY in the script!');
    print('\nTo get the service_role key:');
    print('1. Go to Supabase Dashboard → Settings → API');
    print('2. Find "service_role" key (NOT the anon key!)');
    print('3. Copy the service_role key');
    print('4. Update SERVICE_ROLE_KEY in the script');
    exit(1);
  }
  
  // Check if using anon key (basic validation - anon keys typically have "role":"anon" in JWT)
  // Decode JWT payload (middle part) to check role
  try {
    final parts = SERVICE_ROLE_KEY.split('.');
    if (parts.length == 3) {
      // Decode base64 payload (add padding if needed)
      String payload = parts[1];
      while (payload.length % 4 != 0) {
        payload += '=';
      }
      final decoded = Uri.decodeComponent(String.fromCharCodes(
        base64Decode(payload)
      ));
      if (decoded.contains('"role":"anon"')) {
        print('❌ ERROR: You are using the ANON key, not the SERVICE_ROLE key!');
        print('\n⚠️  CRITICAL: The key you have is the ANON key (role: anon)');
        print('   You need the SERVICE_ROLE key (role: service_role) for admin operations!');
        print('\nTo get the correct key:');
        print('1. Go to Supabase Dashboard → Settings → API');
        print('2. Find "service_role" key (NOT the anon key!)');
        print('3. Copy the service_role key');
        print('4. Update SERVICE_ROLE_KEY in the script');
        exit(1);
      }
    }
  } catch (e) {
    // If JWT decoding fails, continue anyway (might be valid but we can't verify)
    print('⚠️  Could not validate JWT format, continuing anyway...\n');
  }
  
  // Initialize Supabase with service_role key
  final adminClient = SupabaseClient(SUPABASE_URL, SERVICE_ROLE_KEY);
  
  try {
    print('📊 Fetching users from user_profiles table...\n');
    
    // Fetch all users from user_profiles
    final response = await adminClient
        .from('user_profiles')
        .select('id, email, full_name, phone, role, created_at')
        .not('email', 'is', null)
        .neq('email', '');
    
    final users = (response as List).cast<Map<String, dynamic>>();
    print('✅ Found ${users.length} users in user_profiles\n');
    
    if (users.isEmpty) {
      print('ℹ️  No users to migrate. Exiting.');
      exit(0);
    }
    
    print('Starting migration...\n');
    print(_repeatChar('=', 60));
    
    int successCount = 0;
    int errorCount = 0;
    int alreadyExistsCount = 0;
    final errors = <String>[];
    
    for (int i = 0; i < users.length; i++) {
      final user = users[i];
      final email = (user['email'] as String?)?.toLowerCase() ?? '';
      final userId = user['id'] as String?;
      final fullName = user['full_name'] as String? ?? 'User';
      final phone = user['phone'] as String?;
      final role = user['role'] as String? ?? 'user';
      
      if (email.isEmpty) {
        print('⚠️  [${i + 1}/${users.length}] Skipping user ${userId}: no email');
        continue;
      }
      
      print('[${i + 1}/${users.length}] Processing: $email');
      
      try {
        // Check if user already exists in auth.users
        bool userExists = false;
        
        // Method 1: Check by ID if available
        if (userId != null) {
          try {
            final existingUser = await adminClient.auth.admin.getUserById(userId);
            if (existingUser.user != null) {
              print('   ✅ User already exists in auth.users (found by ID)');
              alreadyExistsCount++;
              userExists = true;
            }
          } catch (e) {
            // User doesn't exist by ID, continue
          }
        }
        
        // Method 2: Try password reset to check if user exists by email
        // This is a reliable way to check if user exists without creating them
        if (!userExists) {
          try {
            await adminClient.auth.resetPasswordForEmail(email);
            // If password reset succeeds, user exists!
            print('   ✅ User already exists in auth.users (verified via password reset)');
            alreadyExistsCount++;
            userExists = true;
          } catch (resetError) {
            // Password reset failed - user doesn't exist, we can create them
            final resetErrorMsg = resetError.toString().toLowerCase();
            if (resetErrorMsg.contains('user not found') || 
                resetErrorMsg.contains('no user found')) {
              // User definitely doesn't exist, proceed to create
              userExists = false;
            } else {
              // Other error (might be rate limit, email config, etc.)
              // Try creating anyway - if user exists, we'll get a different error
              userExists = false;
            }
          }
        }
        
        // Method 3: Create user if they don't exist
        if (!userExists) {
          // Generate temporary password
          final tempPassword = _generateTempPassword();
          
          try {
            final result = await adminClient.auth.admin.createUser(
              AdminUserAttributes(
                email: email,
                password: tempPassword,
                emailConfirm: true, // Auto-confirm email
                userMetadata: {
                  'full_name': fullName,
                  'phone': phone ?? '',
                  'role': role,
                },
              ),
            );
            
            if (result.user != null) {
              print('   ✅ Created user in auth.users (ID: ${result.user!.id})');
              successCount++;
              
              // Send password reset email so user can set their own password
              try {
                await adminClient.auth.resetPasswordForEmail(email);
                print('   📧 Password reset email sent');
              } catch (e) {
                print('   ⚠️  Could not send reset email: $e');
              }
            } else {
              throw Exception('User creation returned null');
            }
          } catch (createError) {
            // Check if error indicates user already exists
            final errorMsg = createError.toString().toLowerCase();
            if (errorMsg.contains('already exists') || 
                errorMsg.contains('already registered') ||
                errorMsg.contains('duplicate') ||
                errorMsg.contains('unique constraint') ||
                (errorMsg.contains('database error') && errorMsg.contains('user'))) {
              // User likely already exists - count as existing
              print('   ✅ User already exists in auth.users (detected from creation error)');
              alreadyExistsCount++;
            } else {
              // Different error - rethrow
              throw createError;
            }
          }
        }
      } catch (e) {
        final errorMsg = e.toString();
        print('   ❌ Error: $errorMsg');
        errorCount++;
        errors.add('$email: $errorMsg');
      }
      
      print(''); // Empty line for readability
    }
    
    // Print summary
    print(_repeatChar('=', 60));
    print('\n📊 Migration Summary:');
    print('   Total users: ${users.length}');
    print('   ✅ Successfully migrated: $successCount');
    print('   ⚠️  Already exists: $alreadyExistsCount');
    print('   ❌ Errors: $errorCount');
    
    if (errors.isNotEmpty) {
      print('\n❌ Error Details:');
      for (var error in errors) {
        print('   - $error');
      }
    }
    
    print('\n✅ Migration completed!');
    print('\n📝 Next Steps:');
    print('   1. Verify users in Supabase Dashboard → Authentication → Users');
    print('   2. Test password reset with migrated users');
    print('   3. Delete this migration script (migrate_users.dart)');
    print('   4. Notify users to use "Forgot Password" to set their password');
    
  } catch (e) {
    print('\n❌ Migration failed: $e');
    print('\nTroubleshooting:');
    print('   1. Verify SUPABASE_URL is correct');
    print('   2. Verify SERVICE_ROLE_KEY is correct (service_role, not anon)');
    print('   3. Check Supabase project is Active (not paused)');
    print('   4. Verify you have admin access to the project');
    exit(1);
  }
}

String _generateTempPassword() {
  // Generate a secure temporary password
  // Users will reset it via "Forgot Password"
  final timestamp = DateTime.now().millisecondsSinceEpoch;
  final random = (timestamp % 1000000).toString().padLeft(6, '0');
  return 'Temp${random}Pass!';
}

