-- AGGRESSIVE FIX: Completely reset RLS and create most permissive policies
-- This will drop ALL policies and recreate only the essential INSERT policies

-- ============================================
-- PART 1: loans table - Complete reset
-- ============================================

-- Step 1: Drop ALL policies (including SELECT, UPDATE, DELETE)
DO $$
DECLARE
    r RECORD;
    dropped_count INTEGER := 0;
BEGIN
    FOR r IN 
        SELECT policyname 
        FROM pg_policies 
        WHERE schemaname = 'public' AND tablename = 'loans'
    LOOP
        BEGIN
            EXECUTE format('DROP POLICY IF EXISTS %I ON public.loans', r.policyname);
            dropped_count := dropped_count + 1;
            RAISE NOTICE 'Dropped policy: %', r.policyname;
        EXCEPTION WHEN OTHERS THEN
            RAISE NOTICE 'Could not drop policy %: %', r.policyname, SQLERRM;
        END;
    END LOOP;
    RAISE NOTICE '✅ Dropped % policies from loans table', dropped_count;
END $$;

-- Step 2: Disable then re-enable RLS (force refresh)
ALTER TABLE public.loans DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.loans ENABLE ROW LEVEL SECURITY;

-- Step 3: Create ONLY the essential INSERT policies (most permissive)
-- Create anon policy FIRST (most important for your case)
CREATE POLICY "anon_insert_loans"
ON public.loans FOR INSERT
TO anon
WITH CHECK (true);

CREATE POLICY "authenticated_insert_loans"
ON public.loans FOR INSERT
TO authenticated
WITH CHECK (true);

-- Step 4: Verify
DO $$
DECLARE
    anon_exists BOOLEAN;
    auth_exists BOOLEAN;
BEGIN
    SELECT EXISTS (
        SELECT 1 FROM pg_policies 
        WHERE schemaname = 'public' 
        AND tablename = 'loans' 
        AND cmd = 'INSERT'
        AND roles::text LIKE '%anon%'
    ) INTO anon_exists;
    
    SELECT EXISTS (
        SELECT 1 FROM pg_policies 
        WHERE schemaname = 'public' 
        AND tablename = 'loans' 
        AND cmd = 'INSERT'
        AND roles::text LIKE '%authenticated%'
    ) INTO auth_exists;
    
    IF NOT anon_exists THEN
        RAISE EXCEPTION 'CRITICAL ERROR: anon policy not created!';
    END IF;
    
    IF NOT auth_exists THEN
        RAISE EXCEPTION 'CRITICAL ERROR: authenticated policy not created!';
    END IF;
    
    RAISE NOTICE '✅ Both INSERT policies verified for loans table';
END $$;

-- ============================================
-- PART 2: loan_documents table - Complete reset
-- ============================================

-- Step 1: Drop ALL policies
DO $$
DECLARE
    r RECORD;
    dropped_count INTEGER := 0;
BEGIN
    FOR r IN 
        SELECT policyname 
        FROM pg_policies 
        WHERE schemaname = 'public' AND tablename = 'loan_documents'
    LOOP
        BEGIN
            EXECUTE format('DROP POLICY IF EXISTS %I ON public.loan_documents', r.policyname);
            dropped_count := dropped_count + 1;
            RAISE NOTICE 'Dropped policy: %', r.policyname;
        EXCEPTION WHEN OTHERS THEN
            RAISE NOTICE 'Could not drop policy %: %', r.policyname, SQLERRM;
        END;
    END LOOP;
    RAISE NOTICE '✅ Dropped % policies from loan_documents table', dropped_count;
END $$;

-- Step 2: Disable then re-enable RLS (force refresh)
ALTER TABLE public.loan_documents DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.loan_documents ENABLE ROW LEVEL SECURITY;

-- Step 3: Create ONLY the essential INSERT policies
CREATE POLICY "anon_insert_loan_documents"
ON public.loan_documents FOR INSERT
TO anon
WITH CHECK (true);

CREATE POLICY "authenticated_insert_loan_documents"
ON public.loan_documents FOR INSERT
TO authenticated
WITH CHECK (true);

-- Step 4: Verify
DO $$
DECLARE
    anon_exists BOOLEAN;
    auth_exists BOOLEAN;
BEGIN
    SELECT EXISTS (
        SELECT 1 FROM pg_policies 
        WHERE schemaname = 'public' 
        AND tablename = 'loan_documents' 
        AND cmd = 'INSERT'
        AND roles::text LIKE '%anon%'
    ) INTO anon_exists;
    
    SELECT EXISTS (
        SELECT 1 FROM pg_policies 
        WHERE schemaname = 'public' 
        AND tablename = 'loan_documents' 
        AND cmd = 'INSERT'
        AND roles::text LIKE '%authenticated%'
    ) INTO auth_exists;
    
    IF NOT anon_exists THEN
        RAISE EXCEPTION 'CRITICAL ERROR: anon policy not created for loan_documents!';
    END IF;
    
    IF NOT auth_exists THEN
        RAISE EXCEPTION 'CRITICAL ERROR: authenticated policy not created for loan_documents!';
    END IF;
    
    RAISE NOTICE '✅ Both INSERT policies verified for loan_documents table';
END $$;

-- ============================================
-- FINAL VERIFICATION
-- ============================================

SELECT 
    'Final Status' as check_type,
    tablename,
    CASE WHEN relforcerowsecurity THEN '✅ RLS ENABLED' ELSE '❌ RLS DISABLED' END as rls_status,
    (SELECT COUNT(*) FROM pg_policies WHERE tablename = t.tablename AND cmd = 'INSERT') as insert_policy_count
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


