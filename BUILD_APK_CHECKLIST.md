# APK Build Checklist

Use this checklist to ensure your APK works perfectly with Supabase.

## Pre-Build Checklist

### 1. Supabase Setup ✅
- [ ] Run `RUN_ALL_SETUP_SCRIPTS.sql` in Supabase SQL Editor
  - This sets up all RLS policies, foreign keys, and permissions
  - OR run individual scripts:
    - [ ] `FIX_USER_PROFILES_RLS.sql` - User signup/login
    - [ ] `FIX_CART_RLS_FOR_LOCAL_AUTH.sql` - Cart operations
    - [ ] `FIX_LOANS_RLS_FOR_LOCAL_AUTH.sql` - Loan applications
    - [ ] `FIX_LOAN_DOCUMENTS_FK.sql` - Loan documents
    - [ ] `FIX_STORAGE_FINAL.sql` - Profile images (optional)

### 2. Get Supabase Credentials ✅
- [ ] Go to Supabase Dashboard → Settings → API
- [ ] Copy Project URL
- [ ] Copy anon/public key
- [ ] Verify project is **Active** (not paused)

### 3. Update Build Script ✅
- [ ] Open `build_release.bat` (or `build_release.ps1`)
- [ ] Replace `SUPABASE_URL` with your actual URL
- [ ] Replace `SUPABASE_ANON_KEY` with your actual key
- [ ] Save the file

### 4. Build the APK ✅
- [ ] Run `build_release.bat` (Windows CMD) or `build_release.ps1` (PowerShell)
- [ ] Wait for build to complete
- [ ] Check for errors in build output
- [ ] Verify APK exists at: `build/app/outputs/flutter-apk/app-release.apk`

## Post-Build Testing Checklist

### 5. Install and Test ✅
- [ ] Install APK on Android device
- [ ] Test **New User Signup:**
  - [ ] Create account with new email
  - [ ] Should save to Supabase without errors
  - [ ] Should be able to login immediately after signup
- [ ] Test **Existing User Login:**
  - [ ] Login with existing credentials
  - [ ] Should work without "user not found" errors
- [ ] Test **Add to Cart:**
  - [ ] Add products to cart
  - [ ] Should work without RLS errors
  - [ ] Cart should persist
- [ ] Test **Loan Application:**
  - [ ] Submit general loan application
  - [ ] Submit product loan application
  - [ ] Should save to Supabase without errors
- [ ] Test **Profile Image Upload:**
  - [ ] Upload profile image
  - [ ] Should save to Supabase storage

## Troubleshooting

If any test fails:

### Signup/Login Issues
- **Error**: "User not found" or "RLS policy violation"
- **Fix**: Run `FIX_USER_PROFILES_RLS.sql` again

### Cart Issues
- **Error**: "RLS policy violation" when adding to cart
- **Fix**: Run `FIX_CART_RLS_FOR_LOCAL_AUTH.sql` again

### Loan Application Issues
- **Error**: "RLS policy violation" or "foreign key constraint"
- **Fix**: Run `FIX_LOANS_RLS_FOR_LOCAL_AUTH.sql` and `FIX_LOAN_DOCUMENTS_FK.sql` again

### Connection Issues
- **Error**: "Failed host lookup" or "Cannot connect"
- **Fix**: 
  1. Verify Supabase URL is correct
  2. Check project is active in Supabase Dashboard
  3. Test internet connection on device
  4. Verify credentials in build script

## Success Criteria

Your APK is ready when:
- ✅ New users can sign up successfully
- ✅ Existing users can log in successfully
- ✅ Products can be added to cart
- ✅ Loan applications can be submitted
- ✅ All data is saved to Supabase
- ✅ No RLS or connection errors

## APK Location

After successful build:
```
build/app/outputs/flutter-apk/app-release.apk
```

## Distribution

Once all tests pass:
1. The APK is ready for distribution
2. Share the APK file with users
3. Users can install directly on Android devices
4. All features will work with Supabase connection



















