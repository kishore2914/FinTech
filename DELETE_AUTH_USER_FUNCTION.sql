-- Create function to delete user from auth.users table
-- This function can be called from the app to delete users from Supabase Auth
-- Run this in Supabase SQL Editor BEFORE running FIX_ACCOUNT_DELETION_RLS.sql
--
-- IMPORTANT: This function allows users to delete themselves from auth.users
-- This is required for complete account deletion so users cannot login again

-- Step 1: Create the function (handles both UUID and TEXT input)
CREATE OR REPLACE FUNCTION delete_auth_user(user_id TEXT)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
    deleted_count INTEGER;
BEGIN
    -- Delete from auth.users table
    -- Note: This requires SECURITY DEFINER to access auth schema
    -- Try UUID first, then TEXT if UUID conversion fails
    BEGIN
        DELETE FROM auth.users
        WHERE id = user_id::UUID;
        GET DIAGNOSTICS deleted_count = ROW_COUNT;
    EXCEPTION WHEN OTHERS THEN
        -- If UUID conversion fails, try as TEXT
        DELETE FROM auth.users
        WHERE id::TEXT = user_id;
        GET DIAGNOSTICS deleted_count = ROW_COUNT;
    END;
    
    -- Return true if deletion was successful
    IF deleted_count > 0 THEN
        RAISE NOTICE '✅ Successfully deleted user from auth.users: %', user_id;
        RETURN TRUE;
    ELSE
        RAISE WARNING '⚠️ No user found in auth.users with id: %', user_id;
        RETURN FALSE;
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        -- Log error and re-raise so caller knows it failed
        RAISE EXCEPTION 'Error deleting auth user %: %', user_id, SQLERRM;
END;
$$;

-- Step 2: Grant execute permission to authenticated users
GRANT EXECUTE ON FUNCTION delete_auth_user(TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION delete_auth_user(TEXT) TO anon;

-- Step 3: Verify the function was created
SELECT 
    '✅ delete_auth_user function created successfully' as status,
    proname as function_name,
    proargtypes::regtype[] as argument_types
FROM pg_proc
WHERE proname = 'delete_auth_user';

-- Note: After running this, also run FIX_ACCOUNT_DELETION_RLS.sql
-- to set up RLS policies for account deletion



