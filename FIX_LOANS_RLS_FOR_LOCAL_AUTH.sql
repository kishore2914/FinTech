-- Fix RLS Policies for Loans Tables to Work with Local Authentication
-- This ensures ALL users (new and existing) can submit loan applications without errors
-- Run this in your Supabase SQL Editor

-- ============================================
-- STEP 1: Drop ALL existing RLS policies
-- ============================================
DO $$
DECLARE
    r RECORD;
BEGIN
    -- Drop all policies on loans table
    FOR r IN 
        SELECT policyname 
        FROM pg_policies 
        WHERE schemaname = 'public' AND tablename = 'loans'
    LOOP
        BEGIN
            EXECUTE format('DROP POLICY IF EXISTS %I ON loans', r.policyname);
            RAISE NOTICE 'Dropped policy: % on loans', r.policyname;
        EXCEPTION WHEN OTHERS THEN
            RAISE NOTICE 'Could not drop policy %: %', r.policyname, SQLERRM;
        END;
    END LOOP;
    
    -- Drop all policies on loan_documents table
    FOR r IN 
        SELECT policyname 
        FROM pg_policies 
        WHERE schemaname = 'public' AND tablename = 'loan_documents'
    LOOP
        BEGIN
            EXECUTE format('DROP POLICY IF EXISTS %I ON loan_documents', r.policyname);
            RAISE NOTICE 'Dropped policy: % on loan_documents', r.policyname;
        EXCEPTION WHEN OTHERS THEN
            RAISE NOTICE 'Could not drop policy %: %', r.policyname, SQLERRM;
        END;
    END LOOP;
    
    -- Drop all policies on product_loans table
    FOR r IN 
        SELECT policyname 
        FROM pg_policies 
        WHERE schemaname = 'public' AND tablename = 'product_loans'
    LOOP
        BEGIN
            EXECUTE format('DROP POLICY IF EXISTS %I ON product_loans', r.policyname);
            RAISE NOTICE 'Dropped policy: % on product_loans', r.policyname;
        EXCEPTION WHEN OTHERS THEN
            RAISE NOTICE 'Could not drop policy %: %', r.policyname, SQLERRM;
        END;
    END LOOP;
    
    RAISE NOTICE '✅ All existing policies dropped';
END $$;

-- ============================================
-- STEP 2: DISABLE RLS (RECOMMENDED for local auth)
-- ============================================
-- This is the simplest solution for local authentication
-- Since we're using local auth, auth.uid() is null, so RLS policies won't work properly

ALTER TABLE loans DISABLE ROW LEVEL SECURITY;
ALTER TABLE loan_documents DISABLE ROW LEVEL SECURITY;
ALTER TABLE product_loans DISABLE ROW LEVEL SECURITY;

-- ============================================
-- STEP 3: Grant ALL permissions to all roles
-- ============================================
GRANT ALL ON TABLE loans TO authenticated;
GRANT ALL ON TABLE loans TO anon;
GRANT ALL ON TABLE loans TO service_role;

GRANT ALL ON TABLE loan_documents TO authenticated;
GRANT ALL ON TABLE loan_documents TO anon;
GRANT ALL ON TABLE loan_documents TO service_role;

GRANT ALL ON TABLE product_loans TO authenticated;
GRANT ALL ON TABLE product_loans TO anon;
GRANT ALL ON TABLE product_loans TO service_role;

-- ============================================
-- ALTERNATIVE: If you want to keep RLS enabled
-- ============================================
-- Uncomment the section below if you prefer to keep RLS enabled
-- This creates very permissive policies that work with local auth

/*
-- Re-enable RLS
ALTER TABLE loans ENABLE ROW LEVEL SECURITY;
ALTER TABLE loan_documents ENABLE ROW LEVEL SECURITY;
ALTER TABLE product_loans ENABLE ROW LEVEL SECURITY;

-- Create permissive policies for loans table
-- Allow ALL authenticated and anon users to INSERT (no restrictions)
CREATE POLICY "Allow all authenticated users to insert loans" ON loans
    FOR INSERT 
    TO authenticated
    WITH CHECK (true);

CREATE POLICY "Allow all anon users to insert loans" ON loans
    FOR INSERT 
    TO anon
    WITH CHECK (true);

-- Allow ALL authenticated and anon users to SELECT (no restrictions)
CREATE POLICY "Allow all authenticated users to select loans" ON loans
    FOR SELECT 
    TO authenticated
    USING (true);

CREATE POLICY "Allow all anon users to select loans" ON loans
    FOR SELECT 
    TO anon
    USING (true);

-- Allow ALL authenticated and anon users to UPDATE (no restrictions)
CREATE POLICY "Allow all authenticated users to update loans" ON loans
    FOR UPDATE 
    TO authenticated
    USING (true)
    WITH CHECK (true);

CREATE POLICY "Allow all anon users to update loans" ON loans
    FOR UPDATE 
    TO anon
    USING (true)
    WITH CHECK (true);

-- Create permissive policies for loan_documents table
CREATE POLICY "Allow all authenticated users to insert loan documents" ON loan_documents
    FOR INSERT 
    TO authenticated
    WITH CHECK (true);

CREATE POLICY "Allow all anon users to insert loan documents" ON loan_documents
    FOR INSERT 
    TO anon
    WITH CHECK (true);

CREATE POLICY "Allow all authenticated users to select loan documents" ON loan_documents
    FOR SELECT 
    TO authenticated
    USING (true);

CREATE POLICY "Allow all anon users to select loan documents" ON loan_documents
    FOR SELECT 
    TO anon
    USING (true);

-- Create permissive policies for product_loans table
CREATE POLICY "Allow all authenticated users to insert product loans" ON product_loans
    FOR INSERT 
    TO authenticated
    WITH CHECK (true);

CREATE POLICY "Allow all anon users to insert product loans" ON product_loans
    FOR INSERT 
    TO anon
    WITH CHECK (true);

CREATE POLICY "Allow all authenticated users to select product loans" ON product_loans
    FOR SELECT 
    TO authenticated
    USING (true);

CREATE POLICY "Allow all anon users to select product loans" ON product_loans
    FOR SELECT 
    TO anon
    USING (true);
*/

-- ============================================
-- STEP 4: Verify the setup
-- ============================================
SELECT 
    '✅ Loans table' as table_name,
    CASE 
        WHEN rowsecurity = true THEN 'RLS ENABLED'
        ELSE 'RLS DISABLED ✅'
    END as rls_status
FROM pg_tables 
WHERE schemaname = 'public' AND tablename = 'loans';

SELECT 
    '✅ Loan_documents table' as table_name,
    CASE 
        WHEN rowsecurity = true THEN 'RLS ENABLED'
        ELSE 'RLS DISABLED ✅'
    END as rls_status
FROM pg_tables 
WHERE schemaname = 'public' AND tablename = 'loan_documents';

SELECT 
    '✅ Product_loans table' as table_name,
    CASE 
        WHEN rowsecurity = true THEN 'RLS ENABLED'
        ELSE 'RLS DISABLED ✅'
    END as rls_status
FROM pg_tables 
WHERE schemaname = 'public' AND tablename = 'product_loans';

-- ============================================
-- STEP 5: Final confirmation
-- ============================================
SELECT 
    '✅ RLS configuration complete!' as status,
    'All users can now submit loan applications without errors' as message,
    'Both product loans and general loans will work correctly' as note;



















