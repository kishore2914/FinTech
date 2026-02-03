# Complete Setup Guide for Release APK

This guide ensures your APK works perfectly with Supabase for all users (new and existing).

## Step 1: Supabase Database Setup (REQUIRED)

Before building the APK, you **MUST** run these SQL scripts in your Supabase SQL Editor:

### 1.1 User Authentication Setup
Run: `FIX_USER_PROFILES_RLS.sql`
- Allows new users to sign up
- Allows existing users to log in
- Fixes RLS policies for user_profiles table

### 1.2 Cart Setup
Run: `FIX_CART_RLS_FOR_LOCAL_AUTH.sql`
- Allows all users to add items to cart
- Fixes RLS policies for cart table

### 1.3 Loan Applications Setup
Run: `FIX_LOANS_RLS_FOR_LOCAL_AUTH.sql`
- Allows all users to submit loan applications
- Fixes RLS for loans, product_loans, and loan_documents tables

### 1.4 Loan Documents Setup
Run: `FIX_LOAN_DOCUMENTS_FK.sql`
- Fixes foreign key constraints for loan documents
- Supports both general loans and product loans

### 1.5 Storage Setup (For Profile Images)
Run: `FIX_STORAGE_FINAL.sql`
- Allows users to upload profile images
- Sets up storage bucket permissions

### 1.6 Address Setup (Optional)
Run: `ADD_ADDRESS_TYPE_COLUMN.sql` (if you want address types)
- Adds address_type column to addresses table

## Step 2: Get Your Supabase Credentials

1. Go to [https://supabase.com](https://supabase.com)
2. Sign in and select your project
3. Go to **Settings** → **API**
4. Copy:
   - **Project URL** (e.g., `https://xxxxx.supabase.co`)
   - **anon/public key** (the `anon` key)

## Step 3: Update Build Script

1. Open `build_release.bat` (or `build_release.ps1`)
2. Replace the placeholder credentials with your actual Supabase URL and anon key
3. Save the file

## Step 4: Build the APK

### Option A: Using the Build Script (Easiest)

**Windows:**
```cmd
cd jewel_finance_app
build_release.bat
```

**Or PowerShell:**
```powershell
cd jewel_finance_app
.\build_release.ps1
```

### Option B: Manual Build

```bash
cd jewel_finance_app
flutter clean
flutter pub get
flutter build apk --release --dart-define=SUPABASE_URL="YOUR_URL" --dart-define=SUPABASE_ANON_KEY="YOUR_KEY"
```

## Step 5: Verify the APK

After building, test these features:

1. **New User Signup:**
   - Install APK on device
   - Try to sign up with a new email
   - Should create user in Supabase without errors

2. **Existing User Login:**
   - Try to login with existing credentials
   - Should work without "user not found" errors

3. **Add to Cart:**
   - Add products to cart
   - Should work without RLS errors

4. **Submit Loan Application:**
   - Fill and submit a loan application
   - Should save to Supabase without errors

5. **Profile Image Upload:**
   - Upload a profile image
   - Should save to Supabase storage

## Troubleshooting

### Error: "Failed host lookup"
- **Fix**: Verify Supabase URL is correct and project is active

### Error: "User not found" during login
- **Fix**: Run `FIX_USER_PROFILES_RLS.sql` in Supabase

### Error: "RLS policy violation" when adding to cart
- **Fix**: Run `FIX_CART_RLS_FOR_LOCAL_AUTH.sql` in Supabase

### Error: "RLS policy violation" when submitting loan
- **Fix**: Run `FIX_LOANS_RLS_FOR_LOCAL_AUTH.sql` and `FIX_LOAN_DOCUMENTS_FK.sql` in Supabase

### APK builds but doesn't connect to Supabase
- **Fix**: 
  1. Check build logs for Supabase initialization
  2. Verify credentials in build script
  3. Check internet connection on device
  4. Verify Supabase project is active

## SQL Scripts Checklist

Before building, ensure you've run:
- [ ] `FIX_USER_PROFILES_RLS.sql` - User signup/login
- [ ] `FIX_CART_RLS_FOR_LOCAL_AUTH.sql` - Cart operations
- [ ] `FIX_LOANS_RLS_FOR_LOCAL_AUTH.sql` - Loan applications
- [ ] `FIX_LOAN_DOCUMENTS_FK.sql` - Loan documents
- [ ] `FIX_STORAGE_FINAL.sql` - Profile images (optional)
- [ ] `ADD_ADDRESS_TYPE_COLUMN.sql` - Address types (optional)

## APK Location

After successful build:
```
build/app/outputs/flutter-apk/app-release.apk
```

## Important Notes

1. **Never commit your Supabase credentials** to version control
2. **Always test the APK** on a real device before distribution
3. **Keep your Supabase project active** - paused projects won't work
4. **Run all SQL scripts** before building to avoid errors



















