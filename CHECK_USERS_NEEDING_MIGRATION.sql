-- Check which users in user_profiles are NOT in auth.users
-- Run this in Supabase SQL Editor to see which users need migration

-- Method 1: Count users needing migration
SELECT 
    COUNT(*) as users_needing_migration,
    'Total users in user_profiles that may need migration' as description
FROM user_profiles
WHERE email IS NOT NULL AND email != '';

-- Method 2: List all users in user_profiles with their emails
-- (You can manually check if they exist in auth.users via Dashboard)
SELECT 
    id,
    email,
    full_name,
    role,
    phone,
    created_at
FROM user_profiles
WHERE email IS NOT NULL AND email != ''
ORDER BY created_at DESC;

-- Method 3: Check specific email
-- Replace 'user@example.com' with the email you want to check
SELECT 
    'user_profiles' as table_name,
    id::text as id,
    email,
    full_name,
    role
FROM user_profiles
WHERE email = 'user@example.com'  -- Replace with actual email
UNION ALL
SELECT 
    'auth.users' as table_name,
    id::text as id,
    email,
    COALESCE(raw_user_meta_data->>'full_name', '') as full_name,
    COALESCE(raw_user_meta_data->>'role', '') as role
FROM auth.users
WHERE email = 'user@example.com';  -- Replace with actual email

-- Method 4: Get users that likely need migration
-- (Users created before the auth.users migration)
SELECT 
    id,
    email,
    full_name,
    role,
    created_at,
    'Needs migration to auth.users' as status
FROM user_profiles
WHERE email IS NOT NULL 
    AND email != ''
    AND created_at < NOW() - INTERVAL '1 day'  -- Adjust date as needed
ORDER BY created_at DESC;

