# Run Migration Script - Step by Step Guide

This guide will help you run the migration script to move users from `user_profiles` to `auth.users`.

## 📋 Prerequisites

1. **Dart SDK installed** (comes with Flutter)
2. **Service Role Key** from Supabase Dashboard
3. **Supabase Project URL**

## 🚀 Step-by-Step Instructions

### Step 1: Get Your Supabase Credentials

1. Go to **Supabase Dashboard** → **Settings** → **API**
2. Copy your **Project URL** (e.g., `https://xxxxx.supabase.co`)
3. Copy your **service_role** key (NOT the anon key!)
   - ⚠️ **Keep this secret!** Never commit it to Git

### Step 2: Update the Script

1. Open `migrate_users.dart` in your editor
2. Find these lines at the top:
   ```dart
   const String SUPABASE_URL = 'YOUR_SUPABASE_URL_HERE';
   const String SERVICE_ROLE_KEY = 'YOUR_SERVICE_ROLE_KEY_HERE';
   ```
3. Replace with your actual values:
   ```dart
   const String SUPABASE_URL = 'https://jkwsfjnlmcwusiycvglt.supabase.co';
   const String SERVICE_ROLE_KEY = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...';
   ```

### Step 3: Run the Script

**Option A: Using Dart directly**

```bash
cd jewel_finance_app
dart migrate_users.dart
```

**Option B: Using Flutter**

```bash
cd jewel_finance_app
flutter pub get
dart migrate_users.dart
```

### Step 4: Monitor Progress

The script will:
- ✅ Show progress for each user
- ✅ Indicate if user already exists
- ✅ Show errors if any occur
- ✅ Display a summary at the end

### Step 5: Verify Migration

1. Go to **Supabase Dashboard** → **Authentication** → **Users**
2. Search for migrated emails
3. Users should appear in the list
4. Test password reset with one of the migrated users

### Step 6: Clean Up

1. **Delete the migration script** after successful migration:
   ```bash
   rm migrate_users.dart  # Linux/Mac
   del migrate_users.dart  # Windows
   ```
2. **Remove service_role key** from the script (if you saved it)
3. **Notify users** to use "Forgot Password" to set their password

## 🔐 Security Notes

- ⚠️ **Never commit service_role key to Git**
- ⚠️ **Delete the script after migration**
- ⚠️ **Don't share the service_role key**
- ⚠️ **Run script in secure environment**

## ❌ Troubleshooting

### Error: "Please update SUPABASE_URL and SERVICE_ROLE_KEY"

**Solution:** Make sure you've updated the constants in the script with your actual values.

### Error: "Invalid API key" or "Unauthorized"

**Solution:** 
- Verify you're using the **service_role** key (not anon key)
- Check the key is correct (no extra spaces)
- Ensure project is Active (not paused)

### Error: "User already exists"

**Solution:** This is normal - the script will skip users that already exist in `auth.users`.

### Error: "Failed to send reset email"

**Solution:**
- Check Supabase Dashboard → Authentication → Email Templates → Reset Password is enabled
- Verify SMTP settings are configured
- Check project is not paused

### Script runs but no users migrated

**Solution:**
- Check if users already exist in `auth.users`
- Verify the query is finding users in `user_profiles`
- Check error messages in the output

## 📊 Expected Output

```
🚀 Starting User Migration Script

============================================================
📊 Fetching users from user_profiles table...

✅ Found 16 users in user_profiles

Starting migration...

============================================================
[1/16] Processing: haridarsan18@gmail.com
   ✅ Created user in auth.users (ID: abc123...)
   📧 Password reset email sent

[2/16] Processing: chennammal03@gmail.com
   ✅ User already exists in auth.users

...

============================================================

📊 Migration Summary:
   Total users: 16
   ✅ Successfully migrated: 14
   ⚠️  Already exists: 2
   ❌ Errors: 0

✅ Migration completed!
```

## ✅ Success Checklist

After migration, verify:

- [ ] All users appear in Authentication → Users
- [ ] Password reset works for migrated users
- [ ] Migration script is deleted
- [ ] Service role key is not committed to Git
- [ ] Users are notified to reset their password

---

**Last Updated:** 2025-01-11









