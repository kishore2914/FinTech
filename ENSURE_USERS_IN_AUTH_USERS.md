# Ensure Users Are in auth.users Table

The password reset feature uses Supabase Auth, which requires users to be in the `auth.users` table (not just `user_profiles` or `users`).

## 🔍 Check if User Exists in auth.users

### Method 1: Via Supabase Dashboard

1. Go to **Supabase Dashboard** → **Authentication** → **Users**
2. Search for the email address
3. If the user appears, they're in `auth.users` ✅
4. If not found, the user needs to be created in `auth.users` ❌

### Method 2: Via SQL Editor

Run this query in **Supabase SQL Editor**:

```sql
-- Check if user exists in auth.users
SELECT 
    id,
    email,
    created_at,
    email_confirmed_at,
    last_sign_in_at
FROM auth.users
WHERE email = 'user@example.com';  -- Replace with actual email
```

## ✅ Solution: Ensure Users Are Created in auth.users

### Option A: Users Should Sign Up Through Supabase Auth

When users sign up, they should be created in `auth.users` automatically. If your app uses custom signup (not Supabase Auth), you need to:

1. **Use Supabase Auth for Signup** (Recommended)
   - Use `client.auth.signUp()` instead of custom user creation
   - This automatically creates users in `auth.users`

2. **Migrate Existing Users** (If you have users in `user_profiles` but not `auth.users`)
   - See migration script below

### Option B: Migrate Existing Users to auth.users

If you have users in `user_profiles` or `users` table but not in `auth.users`, you need to migrate them.

**⚠️ Important:** You cannot directly insert into `auth.users` via SQL. Users must be created through Supabase Auth API.

**Migration Steps:**

1. **Create a migration script** that:
   - Reads users from `user_profiles` or `users` table
   - Creates them in `auth.users` using Supabase Admin API
   - Or have users reset their password (which will create them in `auth.users`)

2. **Use Supabase Admin API** (requires service_role key):

```dart
// Example: Create user in auth.users via Admin API
// This requires service_role key (keep it secret!)
final adminClient = SupabaseClient(
  supabaseUrl,
  serviceRoleKey, // Use service_role key, not anon key
);

await adminClient.auth.admin.createUser(
  AdminUserAttributes(
    email: 'user@example.com',
    password: 'temporary-password',
    emailConfirm: true,
  ),
);
```

3. **Or use Supabase Dashboard:**
   - Go to **Authentication** → **Users** → **Add User**
   - Manually create users (for testing)

## 🔧 Current App Signup Flow

Check your signup flow in:
- `lib/src/screens/auth/local_signup.dart`
- Ensure it uses `client.auth.signUp()` to create users in `auth.users`

If your app creates users in `user_profiles` or `users` table directly (without using Supabase Auth), those users won't be able to use password reset because they don't exist in `auth.users`.

## ✅ Quick Fix for Testing

1. **Create a test user via Supabase Dashboard:**
   - Go to **Authentication** → **Users** → **Add User**
   - Enter email and password
   - Click **Create User**

2. **Test password reset:**
   - Use the email you just created
   - Try forgot password flow
   - Email should be sent ✅

## 📝 Summary

- ✅ Password reset uses `auth.users` table (Supabase Auth)
- ✅ Users must exist in `auth.users` to receive reset emails
- ✅ Use `client.auth.signUp()` for new signups
- ✅ Migrate existing users if needed
- ✅ Test with a user created via Supabase Dashboard

---

**Last Updated:** 2025-01-11









