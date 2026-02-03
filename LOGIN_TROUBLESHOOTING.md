# Login Troubleshooting Guide

## Why Can't I Login with Existing Credentials?

### Common Causes:

1. **Password hash not set in database** (Most Common)
   - Existing users created before password hashing was implemented
   - Solution: The app will automatically set your password on first login attempt

2. **Password hash column doesn't exist**
   - The `password_hash` column hasn't been added to the database
   - Solution: Run `ADD_PASSWORD_HASH_TO_USERS.sql` in Supabase

3. **Wrong password**
   - Password doesn't match what's stored
   - Solution: Try resetting password or contact support

4. **Database connection issues**
   - Can't connect to Supabase
   - Solution: Check internet connection and Supabase configuration

---

## Solutions

### Solution 1: First-Time Login for Existing Users

If you're an existing user (created before password hashing):

1. **Try logging in with any password** (on first attempt after update)
   - The app will automatically set this as your new password
   - Future logins will require this exact password

2. **If that doesn't work:**
   - The app will show: "Account setup incomplete. Please contact support."
   - This means the database update failed

### Solution 2: Run Database Migration

**IMPORTANT:** Run this SQL script in your Supabase SQL Editor:

```sql
-- File: ADD_PASSWORD_HASH_TO_USERS.sql
```

This will:
- Add `password_hash` column to users table/view
- Allow password-based authentication

### Solution 3: Check Database Structure

Run this query in Supabase to check if password_hash exists:

```sql
SELECT 
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns
WHERE table_schema = 'public'
    AND (
        (table_name = 'users' AND column_name = 'password_hash')
        OR (table_name = 'user_profiles' AND column_name = 'password_hash')
    );
```

If no results, run `ADD_PASSWORD_HASH_TO_USERS.sql`.

### Solution 4: Check User's Password Hash Status

Check if your user has a password_hash:

```sql
SELECT 
    id,
    email,
    full_name,
    CASE 
        WHEN password_hash IS NULL OR password_hash = '' 
        THEN 'NO PASSWORD HASH'
        ELSE 'HAS PASSWORD HASH'
    END as password_status
FROM users
WHERE email = 'your-email@example.com';
```

---

## How the Login Process Works Now

### For New Users (After Update):
1. User signs up → Password is hashed and saved to Supabase
2. User signs in → Password is verified against stored hash
3. ✅ Login successful

### For Existing Users (Before Update):
1. User tries to login → System detects no password_hash
2. System sets password_hash with the password they entered
3. ✅ Login successful (password is now set for future logins)

### For Existing Users (After Password is Set):
1. User signs in → Password is verified against stored hash
2. ✅ Login successful

---

## Debug Steps

### Step 1: Check App Logs
When you try to login, check the debug console for:
- `⚠️ No password hash found in Supabase for user: [email]`
- `✅ Password hash set for existing user: [email]`
- `❌ Password mismatch`
- `✅ Password verified successfully`

### Step 2: Verify Database
1. Open Supabase Dashboard
2. Go to Table Editor → `users` table
3. Find your user by email
4. Check if `password_hash` column exists and has a value

### Step 3: Test with New User
1. Create a new account
2. Try logging in
3. If new users work but existing don't → Database migration needed

---

## Quick Fix Commands

### Check if password_hash column exists:
```sql
SELECT column_name 
FROM information_schema.columns 
WHERE table_name = 'users' AND column_name = 'password_hash';
```

### Manually set password hash for a user (if needed):
```sql
-- WARNING: This requires knowing the password hash
-- Use this only for testing or with proper password reset flow
UPDATE users 
SET password_hash = 'your-hashed-password-here'
WHERE email = 'user@example.com';
```

---

## Still Having Issues?

1. **Check Supabase connection:**
   - Verify Supabase URL and API key in `main.dart`
   - Ensure Supabase project is active (not paused)

2. **Check user status:**
   - Verify `is_active = true` in database
   - Check if account was deactivated

3. **Try password reset:**
   - If password hash exists but login fails, password might be wrong
   - Contact support to reset password

4. **Check app logs:**
   - Look for error messages in debug console
   - Share error messages with support

---

## Expected Behavior

### After Running SQL Migration:
- ✅ New users can sign up and login
- ✅ Existing users can login (password will be set on first login)
- ✅ All passwords are securely hashed in database

### If Migration Not Run:
- ❌ Existing users get "Account setup incomplete" error
- ✅ New users work fine (they get password_hash on signup)














