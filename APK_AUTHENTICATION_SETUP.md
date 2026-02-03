# APK Authentication Setup Guide

This guide ensures that the app works correctly as an APK with proper authentication for both existing and new users.

## ✅ Changes Made

### 1. **Android Permissions** (`android/app/src/main/AndroidManifest.xml`)
- ✅ Added `INTERNET` permission - Required for Supabase API calls
- ✅ Added `ACCESS_NETWORK_STATE` permission - To check network connectivity

### 2. **Password Storage in Supabase**
- ✅ Updated `createUser()` method to accept and save `password_hash` to Supabase
- ✅ Updated signup flow to hash password and save it to Supabase
- ✅ Updated sign-in flow to retrieve and verify password hash from Supabase

### 3. **Error Handling**
- ✅ Improved error messages for network connectivity issues
- ✅ Better handling of duplicate email errors
- ✅ Clear error messages for missing password hash

## 📋 Required Database Setup

### Step 1: Add password_hash Column
Run the SQL script in your Supabase SQL Editor:
```sql
-- File: ADD_PASSWORD_HASH_TO_USERS.sql
```
This will:
- Add `password_hash` column to the `users` table if it doesn't exist
- Create indexes on email and phone for faster lookups

### Step 2: Verify Users Table Structure
Ensure your `users` table has these columns:
- `id` (TEXT/UUID)
- `email` (TEXT, UNIQUE)
- `password_hash` (TEXT) - **NEW**
- `role` (TEXT)
- `full_name` (TEXT)
- `phone` (TEXT, nullable)
- `is_active` (BOOLEAN)
- `created_at` (TIMESTAMP)

## 🔐 How Authentication Works

### New User Signup:
1. User enters email, password, name, phone
2. System checks if email already exists in Supabase
3. Password is hashed using SHA256 (password + salt)
4. User record is created in Supabase with `password_hash`
5. Session is stored locally for the app

### Existing User Sign-in:
1. User enters email/phone and password
2. System fetches user from Supabase by email or phone
3. Password is hashed and compared with stored `password_hash`
4. If match, user session is created locally
5. User is logged in

## 🚀 Building APK

### Prerequisites:
1. ✅ Supabase URL and API key configured in `main.dart`
2. ✅ `password_hash` column added to users table (run SQL script)
3. ✅ Internet permission added to AndroidManifest.xml

### Build Commands:
```bash
# Build release APK
flutter build apk --release

# Build app bundle (for Play Store)
flutter build appbundle --release
```

## ⚠️ Important Notes

1. **Password Hashing**: Uses SHA256 with salt (`jewel_finance_salt`)
   - Same password always produces same hash
   - Stored in Supabase for verification

2. **Network Connectivity**: 
   - App requires internet connection for authentication
   - Clear error messages shown if Supabase is unreachable

3. **Existing Users**: 
   - Users created before this update won't have `password_hash`
   - They'll need to reset password or contact support
   - New signups will work immediately

4. **Security**:
   - Passwords are never stored in plain text
   - Only password hashes are stored
   - Local session data is stored securely

## 🧪 Testing Checklist

- [ ] New user can sign up successfully
- [ ] New user details are saved in Supabase
- [ ] Existing user can sign in with correct password
- [ ] Sign in fails with incorrect password
- [ ] Error messages display correctly for network issues
- [ ] App works correctly as APK (not just debug mode)
- [ ] Internet permission is granted on device

## 🔧 Troubleshooting

### Issue: "Cannot connect to Supabase"
- Check internet connection
- Verify Supabase URL and API key in `main.dart`
- Ensure Supabase project is active (not paused)

### Issue: "Invalid password" for existing users
- User may not have `password_hash` in database
- Run migration script or have user reset password

### Issue: "Email already registered"
- User exists in Supabase
- They should sign in instead of signing up

### Issue: APK doesn't connect to Supabase
- Verify `INTERNET` permission in AndroidManifest.xml
- Check if device has internet access
- Verify Supabase project is not paused














