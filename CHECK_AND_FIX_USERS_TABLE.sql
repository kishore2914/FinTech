-- Check and Fix Users Table Access Issues
-- Run this in your Supabase SQL Editor to diagnose and fix the login issue

-- ============================================
-- STEP 1: Check if users table exists
-- ============================================
SELECT 
    table_name,
    table_schema
FROM information_schema.tables 
WHERE table_schema = 'public' 
    AND table_name = 'users';

-- ============================================
-- STEP 2: Check current RLS status
-- ============================================
SELECT 
    tablename,
    rowsecurity as "RLS Enabled"
FROM pg_tables 
WHERE schemaname = 'public' 
    AND tablename = 'users';

-- ============================================
-- STEP 3: Count users in table
-- ============================================
SELECT COUNT(*) as total_users FROM public.users;

-- ============================================
-- STEP 4: Show all users (if any exist)
-- ============================================
SELECT 
    id,
    email,
    full_name,
    phone,
    role,
    is_active,
    created_at
FROM public.users
ORDER BY created_at DESC
LIMIT 20;

-- ============================================
-- STEP 5: Check RLS policies
-- ============================================
SELECT 
    schemaname,
    tablename,
    policyname,
    permissive,
    roles,
    cmd,
    qual,
    with_check
FROM pg_policies 
WHERE schemaname = 'public' 
    AND tablename = 'users';

-- ============================================
-- STEP 6: DISABLE RLS (if blocking access)
-- ============================================
-- Uncomment the line below if RLS is blocking access:
-- ALTER TABLE public.users DISABLE ROW LEVEL SECURITY;

-- ============================================
-- STEP 7: Grant permissions to all roles
-- ============================================
GRANT ALL ON TABLE public.users TO authenticated;
GRANT ALL ON TABLE public.users TO anon;
GRANT ALL ON TABLE public.users TO service_role;

-- ============================================
-- STEP 8: Verify table structure
-- ============================================
SELECT 
    column_name,
    data_type,
    is_nullable,
    column_default
FROM information_schema.columns 
WHERE table_schema = 'public' 
    AND table_name = 'users'
ORDER BY ordinal_position;

-- ============================================
-- STEP 9: Check for user with phone 9344172521
-- ============================================
SELECT 
    id,
    email,
    full_name,
    phone,
    role
FROM public.users
WHERE phone LIKE '%9344172521%'
    OR phone = '9344172521'
    OR phone = '+919344172521'
    OR phone = '919344172521';

-- ============================================
-- STEP 10: If user exists but phone is different, update it
-- ============================================
-- Uncomment and modify if you find the user with a different phone format:
-- UPDATE public.users 
-- SET phone = '9344172521'
-- WHERE email = 'your-email@example.com';









