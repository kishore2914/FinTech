-- Fix RLS (Row Level Security) for loans and product_loans tables
-- This script ensures loan applications can be submitted to both tables without RLS errors
-- Run this in your Supabase SQL Editor

-- ============================================
-- QUICK FIX: Drop ALL policies and recreate (if you're still getting errors)
-- ============================================
-- If you're still getting RLS errors, uncomment the lines below to completely reset:
-- DROP POLICY IF EXISTS "Allow authenticated users to insert loans" ON public.loans;
-- DROP POLICY IF EXISTS "Allow anonymous users to insert loans" ON public.loans;
-- DROP POLICY IF EXISTS "Allow users to read own loans" ON public.loans;
-- DROP POLICY IF EXISTS "Allow users to update own loans" ON public.loans;
-- DROP POLICY IF EXISTS "Allow users to delete own loans" ON public.loans;
-- DROP POLICY IF EXISTS "Allow merchants to read their loans" ON public.loans;
-- DROP POLICY IF EXISTS "Service role can manage all loans" ON public.loans;

-- ============================================
-- PART 1: Fix loans table RLS policies
-- ============================================

-- Step 1: Drop all existing RLS policies on loans table
-- Using a more aggressive approach to ensure all policies are removed
DO $$
DECLARE
    r RECORD;
    policy_count INTEGER := 0;
BEGIN
    -- First, try to drop policies by name (common ones)
    BEGIN
        DROP POLICY IF EXISTS "Allow authenticated users to insert loans" ON public.loans;
        DROP POLICY IF EXISTS "Allow anonymous users to insert loans" ON public.loans;
        DROP POLICY IF EXISTS "Authenticated users can insert loans" ON public.loans;
        DROP POLICY IF EXISTS "Anonymous users can insert loans" ON public.loans;
        DROP POLICY IF EXISTS "Users can insert loans" ON public.loans;
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'Some policies may not exist: %', SQLERRM;
    END;
    
    -- Then drop all remaining policies dynamically
    FOR r IN 
        SELECT policyname 
        FROM pg_policies 
        WHERE schemaname = 'public' AND tablename = 'loans'
    LOOP
        BEGIN
            EXECUTE format('DROP POLICY IF EXISTS %I ON public.loans', r.policyname);
            RAISE NOTICE 'Dropped policy: %', r.policyname;
            policy_count := policy_count + 1;
        EXCEPTION WHEN OTHERS THEN
            RAISE NOTICE 'Could not drop policy %: %', r.policyname, SQLERRM;
        END;
    END LOOP;
    
    RAISE NOTICE '✅ Dropped % existing policies on loans table', policy_count;
END $$;

-- Step 2: Ensure RLS is enabled on loans table
ALTER TABLE public.loans ENABLE ROW LEVEL SECURITY;

-- Step 3: Create permissive RLS policies for loans table

-- Policy 1: Allow authenticated users to insert loans (for loan applications)
-- This is the most permissive policy - allows ANY authenticated user to insert
CREATE POLICY "Allow authenticated users to insert loans"
ON public.loans FOR INSERT
TO authenticated
WITH CHECK (true);

-- Policy 2: Allow anonymous users to insert loans (for guest applications)
-- This allows unauthenticated users to insert (for guest checkout)
CREATE POLICY "Allow anonymous users to insert loans"
ON public.loans FOR INSERT
TO anon
WITH CHECK (true);

-- Verify the INSERT policies were created
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies 
        WHERE schemaname = 'public' 
        AND tablename = 'loans' 
        AND cmd = 'INSERT'
        AND roles::text LIKE '%authenticated%'
    ) THEN
        RAISE EXCEPTION 'INSERT policy for authenticated users was not created!';
    END IF;
    
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies 
        WHERE schemaname = 'public' 
        AND tablename = 'loans' 
        AND cmd = 'INSERT'
        AND roles::text LIKE '%anon%'
    ) THEN
        RAISE EXCEPTION 'INSERT policy for anonymous users was not created!';
    END IF;
    
    RAISE NOTICE '✅ INSERT policies verified successfully';
END $$;

-- Policy 3: Allow authenticated users to read their own loans
-- Handle both TEXT and UUID types for user_id by casting both to text
CREATE POLICY "Allow users to read own loans"
ON public.loans FOR SELECT
TO authenticated
USING (
    (CAST(user_id AS text) = CAST(auth.uid() AS text))
    OR (user_id IS NULL)
);

-- Policy 4: Allow authenticated users to update their own loans
CREATE POLICY "Allow users to update own loans"
ON public.loans FOR UPDATE
TO authenticated
USING (
    (CAST(user_id AS text) = CAST(auth.uid() AS text))
    OR (user_id IS NULL)
)
WITH CHECK (
    (CAST(user_id AS text) = CAST(auth.uid() AS text))
    OR (user_id IS NULL)
);

-- Policy 5: Allow authenticated users to delete their own loans
CREATE POLICY "Allow users to delete own loans"
ON public.loans FOR DELETE
TO authenticated
USING (
    (CAST(user_id AS text) = CAST(auth.uid() AS text))
    OR (user_id IS NULL)
);

-- Policy 6: Allow merchants to read loans for their products
CREATE POLICY "Allow merchants to read their loans"
ON public.loans FOR SELECT
TO authenticated
USING (
    (CAST(merchant_id AS text) = CAST(auth.uid() AS text))
    OR (merchant_id IS NULL)
);

-- Policy 7: Allow service role full access (for admin operations)
CREATE POLICY "Service role can manage all loans"
ON public.loans FOR ALL
TO service_role
USING (true)
WITH CHECK (true);

-- Step 4: Grant permissions on loans table
GRANT ALL ON TABLE public.loans TO authenticated;
GRANT ALL ON TABLE public.loans TO anon;
GRANT ALL ON TABLE public.loans TO service_role;

-- ============================================
-- PART 2: Fix product_loans table RLS policies
-- ============================================

-- Step 1: Drop all existing RLS policies on product_loans table
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN 
        SELECT policyname 
        FROM pg_policies 
        WHERE schemaname = 'public' AND tablename = 'product_loans'
    LOOP
        BEGIN
            EXECUTE format('DROP POLICY IF EXISTS %I ON public.product_loans', r.policyname);
            RAISE NOTICE 'Dropped policy: %', r.policyname;
        EXCEPTION WHEN OTHERS THEN
            RAISE NOTICE 'Could not drop policy %: %', r.policyname, SQLERRM;
        END;
    END LOOP;
    
    RAISE NOTICE '✅ All existing policies on product_loans dropped';
END $$;

-- Step 2: Ensure RLS is enabled on product_loans table
ALTER TABLE public.product_loans ENABLE ROW LEVEL SECURITY;

-- Step 3: Create permissive RLS policies for product_loans table

-- Policy 1: Allow authenticated users to insert product loans (for loan applications)
CREATE POLICY "Allow authenticated users to insert product loans"
ON public.product_loans FOR INSERT
TO authenticated
WITH CHECK (true);

-- Policy 2: Allow anonymous users to insert product loans (for guest applications)
CREATE POLICY "Allow anonymous users to insert product loans"
ON public.product_loans FOR INSERT
TO anon
WITH CHECK (true);

-- Policy 3: Allow authenticated users to read their own product loans
CREATE POLICY "Allow users to read own product loans"
ON public.product_loans FOR SELECT
TO authenticated
USING (
    (CAST(user_id AS text) = CAST(auth.uid() AS text))
    OR (user_id IS NULL)
);

-- Policy 4: Allow authenticated users to update their own product loans
CREATE POLICY "Allow users to update own product loans"
ON public.product_loans FOR UPDATE
TO authenticated
USING (
    (CAST(user_id AS text) = CAST(auth.uid() AS text))
    OR (user_id IS NULL)
)
WITH CHECK (
    (CAST(user_id AS text) = CAST(auth.uid() AS text))
    OR (user_id IS NULL)
);

-- Policy 5: Allow authenticated users to delete their own product loans
CREATE POLICY "Allow users to delete own product loans"
ON public.product_loans FOR DELETE
TO authenticated
USING (
    (CAST(user_id AS text) = CAST(auth.uid() AS text))
    OR (user_id IS NULL)
);

-- Policy 6: Allow merchants to read product loans for their products
CREATE POLICY "Allow merchants to read their product loans"
ON public.product_loans FOR SELECT
TO authenticated
USING (
    (CAST(merchant_id AS text) = CAST(auth.uid() AS text))
    OR (merchant_id IS NULL)
);

-- Policy 7: Allow service role full access (for admin operations)
CREATE POLICY "Service role can manage all product loans"
ON public.product_loans FOR ALL
TO service_role
USING (true)
WITH CHECK (true);

-- Step 4: Grant permissions
GRANT ALL ON TABLE public.product_loans TO authenticated;
GRANT ALL ON TABLE public.product_loans TO anon;
GRANT ALL ON TABLE public.product_loans TO service_role;

-- ============================================
-- PART 3: Fix loan_documents table RLS policies
-- ============================================

-- Step 1: Drop all existing RLS policies on loan_documents table
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN 
        SELECT policyname 
        FROM pg_policies 
        WHERE schemaname = 'public' AND tablename = 'loan_documents'
    LOOP
        BEGIN
            EXECUTE format('DROP POLICY IF EXISTS %I ON public.loan_documents', r.policyname);
            RAISE NOTICE 'Dropped policy: %', r.policyname;
        EXCEPTION WHEN OTHERS THEN
            RAISE NOTICE 'Could not drop policy %: %', r.policyname, SQLERRM;
        END;
    END LOOP;
    
    RAISE NOTICE '✅ All existing policies on loan_documents dropped';
END $$;

-- Step 2: Ensure RLS is enabled on loan_documents table
ALTER TABLE public.loan_documents ENABLE ROW LEVEL SECURITY;

-- Step 3: Create permissive RLS policies for loan_documents table

-- Policy 1: Allow authenticated users to insert loan documents
CREATE POLICY "Allow authenticated users to insert loan documents"
ON public.loan_documents FOR INSERT
TO authenticated
WITH CHECK (true);

-- Policy 2: Allow anonymous users to insert loan documents
CREATE POLICY "Allow anonymous users to insert loan documents"
ON public.loan_documents FOR INSERT
TO anon
WITH CHECK (true);

-- Policy 3: Allow authenticated users to read their own loan documents
-- Note: loan_documents doesn't have user_id, so we join with loans table
CREATE POLICY "Allow users to read own loan documents"
ON public.loan_documents FOR SELECT
TO authenticated
USING (
    EXISTS (
        SELECT 1 FROM public.loans
        WHERE loans.id = loan_documents.loan_id
        AND (CAST(loans.user_id AS text) = CAST(auth.uid() AS text) OR loans.user_id IS NULL)
    )
    OR EXISTS (
        SELECT 1 FROM public.product_loans
        WHERE product_loans.id = loan_documents.loan_id
        AND (CAST(product_loans.user_id AS text) = CAST(auth.uid() AS text) OR product_loans.user_id IS NULL)
    )
);

-- Policy 4: Allow authenticated users to update their own loan documents
-- Note: loan_documents doesn't have user_id, so we join with loans table
CREATE POLICY "Allow users to update own loan documents"
ON public.loan_documents FOR UPDATE
TO authenticated
USING (
    EXISTS (
        SELECT 1 FROM public.loans
        WHERE loans.id = loan_documents.loan_id
        AND (CAST(loans.user_id AS text) = CAST(auth.uid() AS text) OR loans.user_id IS NULL)
    )
    OR EXISTS (
        SELECT 1 FROM public.product_loans
        WHERE product_loans.id = loan_documents.loan_id
        AND (CAST(product_loans.user_id AS text) = CAST(auth.uid() AS text) OR product_loans.user_id IS NULL)
    )
)
WITH CHECK (
    EXISTS (
        SELECT 1 FROM public.loans
        WHERE loans.id = loan_documents.loan_id
        AND (CAST(loans.user_id AS text) = CAST(auth.uid() AS text) OR loans.user_id IS NULL)
    )
    OR EXISTS (
        SELECT 1 FROM public.product_loans
        WHERE product_loans.id = loan_documents.loan_id
        AND (CAST(product_loans.user_id AS text) = CAST(auth.uid() AS text) OR product_loans.user_id IS NULL)
    )
);

-- Policy 5: Allow service role full access (for admin operations)
CREATE POLICY "Service role can manage all loan documents"
ON public.loan_documents FOR ALL
TO service_role
USING (true)
WITH CHECK (true);

-- Step 4: Grant permissions on loan_documents table
GRANT ALL ON TABLE public.loan_documents TO authenticated;
GRANT ALL ON TABLE public.loan_documents TO anon;
GRANT ALL ON TABLE public.loan_documents TO service_role;

-- ============================================
-- PART 4: Verification and Troubleshooting
-- ============================================

-- Check if RLS is enabled on loans table
SELECT 
    'RLS Status for loans:' as info,
    CASE WHEN EXISTS (
        SELECT 1 FROM pg_tables 
        WHERE schemaname = 'public' 
        AND tablename = 'loans'
    ) THEN (
        SELECT relforcerowsecurity::text 
        FROM pg_class 
        WHERE relname = 'loans' 
        AND relnamespace = (SELECT oid FROM pg_namespace WHERE nspname = 'public')
    ) ELSE 'Table does not exist' END as rls_enabled;

-- Check if INSERT policies exist for loans table
SELECT 
    'INSERT Policies for loans:' as info,
    policyname,
    roles::text as roles,
    qual as using_expression,
    with_check as with_check_expression
FROM pg_policies 
WHERE schemaname = 'public' 
    AND tablename = 'loans' 
    AND cmd = 'INSERT'
ORDER BY policyname;

-- Verify loans table policies
SELECT 
    '✅ RLS policies created for loans' as status,
    COUNT(*) as policy_count
FROM pg_policies 
WHERE schemaname = 'public' AND tablename = 'loans';

-- Verify product_loans table policies
SELECT 
    '✅ RLS policies created for product_loans' as status,
    COUNT(*) as policy_count
FROM pg_policies 
WHERE schemaname = 'public' AND tablename = 'product_loans';

-- Verify loan_documents table policies
SELECT 
    '✅ RLS policies created for loan_documents' as status,
    COUNT(*) as policy_count
FROM pg_policies 
WHERE schemaname = 'public' AND tablename = 'loan_documents';

-- Show all policies for loans table
SELECT 
    'Loans Table Policies:' as info,
    policyname,
    cmd as operation,
    roles::text as roles
FROM pg_policies 
WHERE schemaname = 'public' AND tablename = 'loans'
ORDER BY policyname;

-- Show all policies for product_loans table
SELECT 
    'Product Loans Table Policies:' as info,
    policyname,
    cmd as operation,
    roles::text as roles
FROM pg_policies 
WHERE schemaname = 'public' AND tablename = 'product_loans'
ORDER BY policyname;

-- Show all policies for loan_documents table
SELECT 
    'Loan Documents Table Policies:' as info,
    policyname,
    cmd as operation,
    roles::text as roles
FROM pg_policies 
WHERE schemaname = 'public' AND tablename = 'loan_documents'
ORDER BY policyname;

-- ============================================
-- TROUBLESHOOTING: If you still get RLS errors
-- ============================================
-- If you're still getting "row-level security policy" errors after running this script:
--
-- 1. Verify the policies were created:
--    Run: SELECT * FROM pg_policies WHERE tablename = 'loans' AND cmd = 'INSERT';
--
-- 2. Check if RLS is enabled:
--    Run: SELECT relforcerowsecurity FROM pg_class WHERE relname = 'loans';
--
-- 3. If policies exist but still getting errors, try temporarily disabling RLS:
--    ALTER TABLE public.loans DISABLE ROW LEVEL SECURITY;
--    (Then re-enable and recreate policies if needed)
--
-- 4. Check your Supabase client authentication:
--    Make sure you're authenticated as 'authenticated' role, not 'anon'
--
-- 5. Verify the user_id format matches:
--    The user_id should be stored as TEXT in the loans table
--    Check: SELECT column_name, data_type FROM information_schema.columns 
--           WHERE table_name = 'loans' AND column_name = 'user_id';
--
-- 6. EMERGENCY FIX: If nothing else works, temporarily disable RLS:
--    (Uncomment the lines below ONLY if policies still don't work)
--    ALTER TABLE public.loans DISABLE ROW LEVEL SECURITY;
--    ALTER TABLE public.product_loans DISABLE ROW LEVEL SECURITY;
--    ALTER TABLE public.loan_documents DISABLE ROW LEVEL SECURITY;
--    WARNING: This disables security - only use for testing!

-- ============================================
-- FINAL VERIFICATION QUERY
-- ============================================
-- Run this query to verify everything is set up correctly:
-- 
-- SELECT 
--     'loans' as table_name,
--     COUNT(*) FILTER (WHERE cmd = 'INSERT' AND roles::text LIKE '%authenticated%') as insert_policies,
--     (SELECT relforcerowsecurity FROM pg_class WHERE relname = 'loans' AND relnamespace = (SELECT oid FROM pg_namespace WHERE nspname = 'public')) as rls_enabled
-- FROM pg_policies 
-- WHERE schemaname = 'public' AND tablename = 'loans'
-- GROUP BY table_name;
