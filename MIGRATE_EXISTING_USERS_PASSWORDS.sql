-- Migrate existing users to have password_hash
-- This script helps existing users who don't have password_hash set
-- Run this in Supabase SQL Editor

-- Step 1: Check which users don't have password_hash
SELECT 
    'Users without password_hash:' as info,
    id,
    email,
    full_name,
    created_at
FROM users
WHERE password_hash IS NULL OR password_hash = '';

-- Step 2: Option 1 - Set a temporary password hash for existing users
-- WARNING: This will require users to reset their password
-- Only run this if you want to force password reset for all users
/*
UPDATE users
SET password_hash = 'NEEDS_RESET'
WHERE password_hash IS NULL OR password_hash = '';
*/

-- Step 3: Option 2 - Allow users to set password on first login
-- This is handled in the app code - users will be prompted to set password

-- Step 4: Verify password_hash column exists
SELECT 
    'Password hash column status:' as info,
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns
WHERE table_schema = 'public'
    AND (
        (table_name = 'users' AND column_name = 'password_hash')
        OR (table_name = 'user_profiles' AND column_name = 'password_hash')
    );














