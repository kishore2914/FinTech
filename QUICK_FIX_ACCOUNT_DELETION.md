# Quick Fix: Account Deletion Error

## Error Message
"Account deletion failed: RLS policies are blocking deletion. Please run "FIX_ACCOUNT_DELETION_RLS.sql" in Supabase SQL Editor to enable account deletion."

## Solution: Run These SQL Scripts in Supabase

### Step 1: Open Supabase Dashboard
1. Go to https://supabase.com/dashboard
2. Select your project
3. Click on **"SQL Editor"** in the left sidebar

### Step 2: Run DELETE_AUTH_USER_FUNCTION.sql (FIRST)
1. In the SQL Editor, click **"New Query"**
2. Open the file `DELETE_AUTH_USER_FUNCTION.sql` from your project
3. **Copy the ENTIRE contents** of the file
4. **Paste it into the SQL Editor**
5. Click **"RUN"** (or press Ctrl+Enter)
6. Wait for it to complete
7. You should see: `✅ delete_auth_user function created successfully`

### Step 3: Run FIX_ACCOUNT_DELETION_RLS.sql (SECOND)
1. In the SQL Editor, click **"New Query"** (or clear the previous query)
2. Open the file `FIX_ACCOUNT_DELETION_RLS.sql` from your project
3. **Copy the ENTIRE contents** of the file (it's about 569 lines)
4. **Paste it into the SQL Editor**
5. Click **"RUN"** (or press Ctrl+Enter)
6. Wait for it to complete (may take a few seconds)
7. Scroll down to see the verification results
8. Check that all tables show `rls_enabled = true` and `delete_policy_count >= 1`

### Step 4: Verify Everything Works
1. Go back to your app
2. Try deleting your account again
3. The error should be gone!

## If You Still See Errors

### Check 1: Did you run BOTH scripts?
- ✅ DELETE_AUTH_USER_FUNCTION.sql (Step 1)
- ✅ FIX_ACCOUNT_DELETION_RLS.sql (Step 2)

### Check 2: Did you copy the ENTIRE file?
- The FIX_ACCOUNT_DELETION_RLS.sql file is 569 lines long
- Make sure you copied everything, not just part of it

### Check 3: Run Verification Script
1. In Supabase SQL Editor, create a new query
2. Open `VERIFY_ACCOUNT_DELETION_SETUP.sql`
3. Copy and paste the entire file
4. Click "RUN"
5. Check the results - all tables should show `✅ READY` status

### Check 4: Check for SQL Errors
- Look at the SQL Editor output
- If you see any red error messages, read them carefully
- Common issues:
  - Missing tables (some tables might not exist - that's okay, the script handles it)
  - Permission errors (make sure you're using the project owner account)

## Still Having Issues?

1. **Check Supabase Logs:**
   - Go to Supabase Dashboard → Logs
   - Look for any error messages related to RLS or policies

2. **Check App Logs:**
   - Look at your app's console/debug output
   - It will show which specific table is blocking deletion

3. **Manual Check:**
   - Run this in SQL Editor to see which tables have DELETE policies:
   ```sql
   SELECT tablename, COUNT(*) as policy_count
   FROM pg_policies
   WHERE schemaname = 'public' 
   AND cmd = 'DELETE'
   GROUP BY tablename;
   ```

## Quick Checklist

- [ ] Opened Supabase Dashboard → SQL Editor
- [ ] Ran DELETE_AUTH_USER_FUNCTION.sql completely
- [ ] Ran FIX_ACCOUNT_DELETION_RLS.sql completely (all 569 lines)
- [ ] Verified no errors in SQL Editor output
- [ ] Tried deleting account again in app
- [ ] Error is gone! ✅




