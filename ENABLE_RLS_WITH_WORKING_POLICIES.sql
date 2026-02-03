-- RE-ENABLE RLS with working policies
-- Since disabling RLS worked, we know the issue is with policy configuration
-- This script creates the simplest, most permissive policies that will definitely work

-- ============================================
-- PART 1: loans table
-- ============================================

-- Step 1: Drop ALL existing policies first
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN 
        SELECT policyname 
        FROM pg_policies 
        WHERE schemaname = 'public' AND tablename = 'loans'
    LOOP
        EXECUTE format('DROP POLICY IF EXISTS %I ON public.loans', r.policyname);
    END LOOP;
END $$;

-- Step 2: Enable RLS
ALTER TABLE public.loans ENABLE ROW LEVEL SECURITY;

-- Step 3: Create the simplest possible INSERT policies
-- Using shorter policy names to avoid any potential issues
CREATE POLICY "anon_can_insert_loans"
ON public.loans FOR INSERT
TO anon
WITH CHECK (true);

CREATE POLICY "auth_can_insert_loans"
ON public.loans FOR INSERT
TO authenticated
WITH CHECK (true);

-- Step 4: Grant explicit permissions (sometimes needed)
GRANT INSERT ON TABLE public.loans TO anon;
GRANT INSERT ON TABLE public.loans TO authenticated;

-- ============================================
-- PART 2: loan_documents table
-- ============================================

-- Step 1: Drop ALL existing policies first
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN 
        SELECT policyname 
        FROM pg_policies 
        WHERE schemaname = 'public' AND tablename = 'loan_documents'
    LOOP
        EXECUTE format('DROP POLICY IF EXISTS %I ON public.loan_documents', r.policyname);
    END LOOP;
END $$;

-- Step 2: Enable RLS
ALTER TABLE public.loan_documents ENABLE ROW LEVEL SECURITY;

-- Step 3: Create the simplest possible INSERT policies
CREATE POLICY "anon_can_insert_loan_docs"
ON public.loan_documents FOR INSERT
TO anon
WITH CHECK (true);

CREATE POLICY "auth_can_insert_loan_docs"
ON public.loan_documents FOR INSERT
TO authenticated
WITH CHECK (true);

-- Step 4: Grant explicit permissions (sometimes needed)
GRANT INSERT ON TABLE public.loan_documents TO anon;
GRANT INSERT ON TABLE public.loan_documents TO authenticated;

-- ============================================
-- VERIFICATION
-- ============================================

-- Check RLS status
SELECT 
    'RLS Status' as check_type,
    tablename,
    CASE WHEN relforcerowsecurity THEN '✅ ENABLED' ELSE '❌ DISABLED' END as rls_status
FROM (
    SELECT 'loans' as tablename, relforcerowsecurity
    FROM pg_class 
    WHERE relname = 'loans' 
        AND relnamespace = (SELECT oid FROM pg_namespace WHERE nspname = 'public')
    UNION ALL
    SELECT 'loan_documents' as tablename, relforcerowsecurity
    FROM pg_class 
    WHERE relname = 'loan_documents' 
        AND relnamespace = (SELECT oid FROM pg_namespace WHERE nspname = 'public')
) t;

-- Check policies exist
SELECT 
    'Policies Created' as check_type,
    tablename,
    policyname,
    roles::text as roles
FROM pg_policies 
WHERE schemaname = 'public' 
    AND tablename IN ('loans', 'loan_documents')
    AND cmd = 'INSERT'
ORDER BY tablename, policyname;

-- Final check: anon policies
SELECT 
    'Critical Check' as check_type,
    tablename,
    CASE 
        WHEN COUNT(*) FILTER (WHERE roles::text LIKE '%anon%') > 0 
        THEN '✅ anon policy EXISTS'
        ELSE '❌ anon policy MISSING'
    END as status
FROM pg_policies 
WHERE schemaname = 'public' 
    AND tablename IN ('loans', 'loan_documents')
    AND cmd = 'INSERT'
GROUP BY tablename;


