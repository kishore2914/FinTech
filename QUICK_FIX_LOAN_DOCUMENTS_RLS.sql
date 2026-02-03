-- QUICK FIX: Allow INSERT into loan_documents table
-- Run this to fix "row-level security policy" errors for loan_documents table

-- Step 1: Drop existing INSERT policies (if any)
DROP POLICY IF EXISTS "Allow authenticated users to insert loan documents" ON public.loan_documents;
DROP POLICY IF EXISTS "Allow anonymous users to insert loan documents" ON public.loan_documents;
DROP POLICY IF EXISTS "Authenticated users can insert loan documents" ON public.loan_documents;
DROP POLICY IF EXISTS "Anonymous users can insert loan documents" ON public.loan_documents;
DROP POLICY IF EXISTS "Users can insert loan documents" ON public.loan_documents;

-- Step 2: Ensure RLS is enabled (force it even if already enabled)
DO $$
BEGIN
    -- Force enable RLS
    ALTER TABLE public.loan_documents ENABLE ROW LEVEL SECURITY;
    RAISE NOTICE '✅ RLS enabled on loan_documents table';
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE '⚠️ Could not enable RLS: %', SQLERRM;
END $$;

-- Step 3: Create the most permissive INSERT policies
-- Drop and recreate to ensure they're correct
DO $$
BEGIN
    -- Create policy for authenticated users
    BEGIN
        CREATE POLICY "Allow authenticated users to insert loan documents"
        ON public.loan_documents FOR INSERT
        TO authenticated
        WITH CHECK (true);
        RAISE NOTICE '✅ Created policy for authenticated users';
    EXCEPTION WHEN duplicate_object THEN
        RAISE NOTICE 'ℹ️ Policy for authenticated users already exists';
    END;
    
    -- Create policy for anonymous users
    BEGIN
        CREATE POLICY "Allow anonymous users to insert loan documents"
        ON public.loan_documents FOR INSERT
        TO anon
        WITH CHECK (true);
        RAISE NOTICE '✅ Created policy for anonymous users';
    EXCEPTION WHEN duplicate_object THEN
        RAISE NOTICE 'ℹ️ Policy for anonymous users already exists';
    END;
END $$;

-- Step 4: Verify policies were created
SELECT 
    'INSERT Policies Created:' as status,
    policyname,
    roles::text as roles
FROM pg_policies 
WHERE schemaname = 'public' 
    AND tablename = 'loan_documents' 
    AND cmd = 'INSERT'
ORDER BY policyname;

-- Step 5: Verify RLS is enabled and policies exist
DO $$
DECLARE
    rls_status BOOLEAN;
    policy_count INTEGER;
BEGIN
    -- Check RLS status
    SELECT relforcerowsecurity INTO rls_status
    FROM pg_class 
    WHERE relname = 'loan_documents' 
        AND relnamespace = (SELECT oid FROM pg_namespace WHERE nspname = 'public');
    
    IF rls_status THEN
        RAISE NOTICE '✅ RLS is ENABLED on loan_documents table';
    ELSE
        RAISE WARNING '❌ RLS is DISABLED on loan_documents table - enabling now...';
        ALTER TABLE public.loan_documents ENABLE ROW LEVEL SECURITY;
        RAISE NOTICE '✅ RLS has been enabled';
    END IF;
    
    -- Count INSERT policies
    SELECT COUNT(*) INTO policy_count
    FROM pg_policies 
    WHERE schemaname = 'public' 
        AND tablename = 'loan_documents' 
        AND cmd = 'INSERT';
    
    IF policy_count >= 2 THEN
        RAISE NOTICE '✅ Found % INSERT policies (expected: 2)', policy_count;
    ELSE
        RAISE WARNING '⚠️ Found only % INSERT policies (expected: 2)', policy_count;
    END IF;
END $$;

-- Display final status
SELECT 
    'Final RLS Status for loan_documents:' as info,
    CASE 
        WHEN relforcerowsecurity THEN '✅ ENABLED'
        ELSE '❌ DISABLED'
    END as rls_status
FROM pg_class 
WHERE relname = 'loan_documents' 
    AND relnamespace = (SELECT oid FROM pg_namespace WHERE nspname = 'public');


