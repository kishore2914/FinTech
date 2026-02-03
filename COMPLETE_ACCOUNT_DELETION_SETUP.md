# Complete Account Deletion Setup Guide

This guide will help you set up complete account deletion so users can delete their accounts and cannot login again.

## ⚠️ IMPORTANT: Run Scripts in Order

You MUST run these scripts in the correct order for account deletion to work properly.

## Step 1: Create Auth User Deletion Function

**File:** `DELETE_AUTH_USER_FUNCTION.sql`

1. Open Supabase Dashboard → SQL Editor
2. Copy and paste the entire contents of `DELETE_AUTH_USER_FUNCTION.sql`
3. Click "RUN"
4. Verify you see: `✅ delete_auth_user function created successfully`

**What this does:**
- Creates a function that allows users to delete themselves from `auth.users`
- Without this, users can still login even after deleting their account data
- This is CRITICAL for complete account deletion

## Step 2: Set Up RLS Policies

**File:** `FIX_ACCOUNT_DELETION_RLS.sql`

1. Open Supabase Dashboard → SQL Editor
2. Copy and paste the entire contents of `FIX_ACCOUNT_DELETION_RLS.sql`
3. Click "RUN"
4. Check the verification output at the end - each table should show:
   - `rls_enabled = true`
   - `delete_policy_count >= 1`

**What this does:**
- Creates DELETE policies on all tables needed for account deletion
- Grants DELETE permissions to authenticated and anon users
- Enables RLS on all relevant tables
- Covers: user_profiles, users, addresses, cart, wishlist, loan_applications, orders, product_loans, loans

## Step 3: Verify Setup

**File:** `VERIFY_ACCOUNT_DELETION_SETUP.sql`

1. Open Supabase Dashboard → SQL Editor
2. Copy and paste the entire contents of `VERIFY_ACCOUNT_DELETION_SETUP.sql`
3. Click "RUN"
4. Check the results:
   - All tables should show `✅ READY` status
   - Each table should have at least 1 DELETE policy
   - RLS should be enabled on all tables

## Step 4: Test Account Deletion

1. Open your app
2. Log in as a test user
3. Go to Profile → Delete Account
4. Confirm deletion
5. Try to log in again with the same credentials
6. Login should fail (user should not exist)

## Troubleshooting

### Error: "Account deletion failed: RLS policies are blocking deletion"

**Solution:**
1. Verify you ran `FIX_ACCOUNT_DELETION_RLS.sql` completely
2. Run `VERIFY_ACCOUNT_DELETION_SETUP.sql` to see which tables are missing policies
3. Check Supabase logs for specific RLS errors

### Error: "Could not delete from auth.users"

**Solution:**
1. Verify you ran `DELETE_AUTH_USER_FUNCTION.sql` FIRST
2. Check that the function exists: Run `SELECT proname FROM pg_proc WHERE proname = 'delete_auth_user';`
3. Verify permissions: The function should be granted to `authenticated` and `anon` roles

### User can still login after deletion

**Solution:**
1. Check if `delete_auth_user` function was created and executed successfully
2. Check Supabase Dashboard → Authentication → Users to see if user still exists
3. Manually delete the user from Authentication → Users if needed
4. Re-run `DELETE_AUTH_USER_FUNCTION.sql` to ensure function is correct

### Foreign Key Constraint Errors

**Solution:**
1. The deletion code deletes related data first (orders, cart, etc.)
2. If you still get foreign key errors, check the foreign key constraints
3. Run the foreign key check in `VERIFY_ACCOUNT_DELETION_SETUP.sql`
4. Ensure foreign keys use `ON DELETE CASCADE` where appropriate

## What Gets Deleted

When a user deletes their account, the following data is removed:

1. **Related Data (deleted first):**
   - Orders
   - Cart items
   - Wishlist items
   - Loan applications
   - Product loans
   - General loans
   - Addresses

2. **User Data:**
   - user_profiles table
   - users table

3. **Authentication:**
   - auth.users (via delete_auth_user function)

## Security Notes

- RLS policies allow authenticated users to delete their own data
- The `delete_auth_user` function uses `SECURITY DEFINER` to access auth schema
- Users can only delete their own accounts (verified by email match)
- All deletions are logged for audit purposes

## Support

If you continue to have issues after following this guide:
1. Check app logs for specific error messages
2. Check Supabase logs for database errors
3. Run verification scripts to identify missing components
4. Contact support with the error messages and verification results




