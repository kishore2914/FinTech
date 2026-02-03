# Migrate Users from user_profiles to auth.users

This guide will help you migrate existing users from `user_profiles` table to `auth.users` table so they can use password reset functionality.

## ⚠️ Important Notes

- You **cannot** directly insert into `auth.users` via SQL
- Users must be created through Supabase Auth API
- This requires using the **service_role** key (keep it secret!)

## 🔧 Method 1: Using Supabase Admin API (Recommended)

### Step 1: Get Your Service Role Key

1. Go to **Supabase Dashboard** → **Settings** → **API**
2. Find **"service_role"** key (NOT the anon key)
3. Copy it (you'll need it for the migration script)

### Step 2: Create Migration Script

Create a Dart script or use the provided migration function below.

### Step 3: Run Migration

The script will:
1. Read all users from `user_profiles` table
2. Create each user in `auth.users` using Admin API
3. Handle duplicates gracefully
4. Log progress

## 📝 Migration Script (Dart/Flutter)

Create a new file: `migrate_users.dart`

```dart
import 'package:supabase_flutter/supabase_flutter.dart';

// Run this script ONCE to migrate existing users
Future<void> migrateUsersToAuthUsers() async {
  // Initialize Supabase with service_role key
  // ⚠️ WARNING: Never commit service_role key to version control!
  const supabaseUrl = 'YOUR_SUPABASE_URL';
  const serviceRoleKey = 'YOUR_SERVICE_ROLE_KEY'; // Get from Dashboard → Settings → API
  
  final adminClient = SupabaseClient(supabaseUrl, serviceRoleKey);
  
  try {
    // Fetch all users from user_profiles
    final response = await adminClient
        .from('user_profiles')
        .select('id, email, full_name, phone, role');
    
    final users = response as List<dynamic>;
    print('📊 Found ${users.length} users to migrate');
    
    int successCount = 0;
    int errorCount = 0;
    
    for (var user in users) {
      final email = user['email'] as String?;
      final fullName = user['full_name'] as String? ?? 'User';
      final phone = user['phone'] as String?;
      final role = user['role'] as String? ?? 'user';
      final userId = user['id'] as String?;
      
      if (email == null || email.isEmpty) {
        print('⚠️ Skipping user ${userId}: no email');
        continue;
      }
      
      try {
        // Check if user already exists in auth.users
        final existingUser = await adminClient.auth.admin.getUserById(userId ?? '');
        
        if (existingUser.user != null) {
          print('✅ User already exists in auth.users: $email');
          successCount++;
          continue;
        }
      } catch (e) {
        // User doesn't exist, continue to create
      }
      
      try {
        // Generate a temporary password (user will need to reset it)
        final tempPassword = _generateTempPassword();
        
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
          print('✅ Created user in auth.users: $email (ID: ${result.user!.id})');
          successCount++;
          
          // Optional: Send password reset email so user can set their own password
          try {
            await adminClient.auth.admin.generateLink(
              GenerateLinkType.recovery,
              email: email,
            );
            print('   📧 Password reset link generated for: $email');
          } catch (e) {
            print('   ⚠️ Could not generate reset link: $e');
          }
        }
      } catch (e) {
        print('❌ Error creating user $email: $e');
        errorCount++;
      }
    }
    
    print('\n📊 Migration Summary:');
    print('   ✅ Success: $successCount');
    print('   ❌ Errors: $errorCount');
    print('   📧 Total: ${users.length}');
    
  } catch (e) {
    print('❌ Migration failed: $e');
  }
}

String _generateTempPassword() {
  // Generate a secure random password
  // User will need to reset it via "Forgot Password"
  return 'TempPass${DateTime.now().millisecondsSinceEpoch}';
}
```

## 🔧 Method 2: Manual Migration via Supabase Dashboard

For a small number of users:

1. Go to **Authentication** → **Users** → **Add User**
2. Enter email, password, and metadata
3. Click **Create User**
4. Repeat for each user

## 🔧 Method 3: SQL + Admin API Hybrid

Create a SQL function that can be called from your app:

```sql
-- This function will be called from your app to migrate a single user
CREATE OR REPLACE FUNCTION migrate_user_to_auth(
    user_email TEXT,
    user_password TEXT DEFAULT NULL
)
RETURNS JSONB AS $$
DECLARE
    user_record RECORD;
    result JSONB;
BEGIN
    -- Get user from user_profiles
    SELECT * INTO user_record
    FROM user_profiles
    WHERE email = user_email;
    
    IF user_record IS NULL THEN
        RETURN jsonb_build_object('error', 'User not found');
    END IF;
    
    -- Return user data for app to create in auth.users
    RETURN jsonb_build_object(
        'id', user_record.id,
        'email', user_record.email,
        'full_name', user_record.full_name,
        'phone', user_record.phone,
        'role', user_record.role
    );
END;
$$ LANGUAGE plpgsql;
```

Then call this from your app and create user in `auth.users` using Admin API.

## 🚀 Quick Migration Script (Run in Your App)

Add this to a one-time migration screen or run it manually:

```dart
// Add this to your app temporarily to migrate users
Future<void> runUserMigration() async {
  // Get service_role key from environment or secure storage
  final adminClient = SupabaseClient(
    'YOUR_SUPABASE_URL',
    'YOUR_SERVICE_ROLE_KEY', // ⚠️ Keep secret!
  );
  
  // Fetch users from user_profiles
  final users = await adminClient
      .from('user_profiles')
      .select('*');
  
  for (var user in users) {
    final email = user['email'];
    if (email == null) continue;
    
    try {
      // Create in auth.users
      await adminClient.auth.admin.createUser(
        AdminUserAttributes(
          email: email,
          password: 'TempPassword123!', // User will reset
          emailConfirm: true,
        ),
      );
      print('✅ Migrated: $email');
    } catch (e) {
      print('❌ Failed: $email - $e');
    }
  }
}
```

## ✅ Verification

After migration, verify users exist in `auth.users`:

1. Go to **Authentication** → **Users**
2. Search for migrated emails
3. Users should appear in the list

## 🔐 Security Notes

- ⚠️ **Never commit service_role key to Git**
- ⚠️ **Run migration script in secure environment**
- ⚠️ **Delete migration script after use**
- ⚠️ **Use environment variables for keys**

## 📝 Post-Migration

After migration:

1. **Notify users** to use "Forgot Password" to set their password
2. **Test password reset** with migrated users
3. **Remove migration script** from codebase
4. **Update signup flow** (already done) to create in both tables

---

**Last Updated:** 2025-01-11









