-- COMPLETE FIX: Fix RLS for both loans and loan_documents tables
-- Run this to fix ALL RLS errors for loan applications
-- This fixes both the loans table and loan_documents table

-- ============================================
-- PART 1: Fix loans table
-- ============================================

-- Step 1: Drop ALL existing policies on loans table (aggressive cleanup)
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
        RAISE NOTICE 'Dropped policy: %', r.policyname;
    END LOOP;
END $$;

-- Step 2: Enable RLS (force it)
ALTER TABLE public.loans ENABLE ROW LEVEL SECURITY;

-- Step 3: Create INSERT policies for loans (most permissive)
-- CRITICAL: anon policy must exist for unauthenticated users
CREATE POLICY "Allow anonymous users to insert loans"
ON public.loans FOR INSERT
TO anon
WITH CHECK (true);

CREATE POLICY "Allow authenticated users to insert loans"
ON public.loans FOR INSERT
TO authenticated
WITH CHECK (true);

-- Verify anon policy was created
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies 
        WHERE schemaname = 'public' 
        AND tablename = 'loans' 
        AND cmd = 'INSERT'
        AND roles::text LIKE '%anon%'
    ) THEN
        RAISE EXCEPTION 'CRITICAL: anon INSERT policy was not created!';
    ELSE
        RAISE NOTICE '✅ anon INSERT policy verified';
    END IF;
END $$;

-- ============================================
-- PART 2: Fix loan_documents table
-- ============================================

-- Step 1: Drop ALL existing policies on loan_documents table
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
        RAISE NOTICE 'Dropped policy: %', r.policyname;
    END LOOP;
END $$;

-- Step 2: Enable RLS (force it)
ALTER TABLE public.loan_documents ENABLE ROW LEVEL SECURITY;

-- Step 3: Create INSERT policies for loan_documents (most permissive)
-- CRITICAL: anon policy must exist for unauthenticated users
CREATE POLICY "Allow anonymous users to insert loan documents"
ON public.loan_documents FOR INSERT
TO anon
WITH CHECK (true);

CREATE POLICY "Allow authenticated users to insert loan documents"
ON public.loan_documents FOR INSERT
TO authenticated
WITH CHECK (true);

-- Verify anon policy was created
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies 
        WHERE schemaname = 'public' 
        AND tablename = 'loan_documents' 
        AND cmd = 'INSERT'
        AND roles::text LIKE '%anon%'
    ) THEN
        RAISE EXCEPTION 'CRITICAL: anon INSERT policy was not created for loan_documents!';
    ELSE
        RAISE NOTICE '✅ anon INSERT policy verified for loan_documents';
    END IF;
END $$;

-- ============================================
-- VERIFICATION
-- ============================================

-- Verify loans table
SELECT 
    'loans table' as table_name,
    CASE WHEN relforcerowsecurity THEN '✅ RLS ENABLED' ELSE '❌ RLS DISABLED' END as rls_status,
    (SELECT COUNT(*) FROM pg_policies WHERE tablename = 'loans' AND cmd = 'INSERT') as insert_policies
FROM pg_class 
WHERE relname = 'loans' 
    AND relnamespace = (SELECT oid FROM pg_namespace WHERE nspname = 'public');

-- Verify loan_documents table
SELECT 
    'loan_documents table' as table_name,
    CASE WHEN relforcerowsecurity THEN '✅ RLS ENABLED' ELSE '❌ RLS DISABLED' END as rls_status,
    (SELECT COUNT(*) FROM pg_policies WHERE tablename = 'loan_documents' AND cmd = 'INSERT') as insert_policies
FROM pg_class 
WHERE relname = 'loan_documents' 
    AND relnamespace = (SELECT oid FROM pg_namespace WHERE nspname = 'public');

-- List all INSERT policies created
SELECT 
    'All INSERT Policies' as info,
    tablename,
    policyname,
    roles::text as roles
FROM pg_policies 
WHERE schemaname = 'public' 
    AND tablename IN ('loans', 'loan_documents')
    AND cmd = 'INSERT'
ORDER BY tablename, policyname;

-- CRITICAL CHECK: Verify anon policies exist
SELECT 
    'CRITICAL CHECK - anon policies:' as check_type,
    tablename,
    CASE 
        WHEN COUNT(*) FILTER (WHERE roles::text LIKE '%anon%') > 0 THEN '✅ anon policy EXISTS'
        ELSE '❌ anon policy MISSING - THIS WILL CAUSE ERRORS!'
    END as status
FROM pg_policies 
WHERE schemaname = 'public' 
    AND tablename IN ('loans', 'loan_documents')
    AND cmd = 'INSERT'
GROUP BY tablename
ORDER BY tablename;

