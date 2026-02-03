-- Fix RLS (Row Level Security) for loans table
-- This script disables RLS or creates permissive policies to allow loan applications
-- Run this in your Supabase SQL Editor

-- Step 1: Drop all existing RLS policies on loans table
-- Use a dynamic approach to drop all policies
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
        EXECUTE format('DROP POLICY IF EXISTS %I ON loans', r.policyname);
    END LOOP;
    
    -- Drop all policies on loan_documents table
    FOR r IN 
        SELECT policyname 
        FROM pg_policies 
        WHERE schemaname = 'public' AND tablename = 'loan_documents'
    LOOP
        EXECUTE format('DROP POLICY IF EXISTS %I ON loan_documents', r.policyname);
    END LOOP;
    
    RAISE NOTICE 'All existing policies dropped';
END $$;

-- Step 2: Enable RLS on loans table (better security practice)
ALTER TABLE loans ENABLE ROW LEVEL SECURITY;

-- Step 3: Also enable RLS on loan_documents table
ALTER TABLE loan_documents ENABLE ROW LEVEL SECURITY;

-- Step 4: Create permissive RLS policies for loans table

-- Policy 1: Allow authenticated users to insert loans (any user can create loan applications)
CREATE POLICY "Authenticated users can insert loans" ON loans
    FOR INSERT 
    TO authenticated
    WITH CHECK (true);

-- Policy 2: Allow users to read their own loans
-- Note: user_id is TEXT, auth.uid() is UUID, so we convert UUID to text for comparison
CREATE POLICY "Users can read own loans" ON loans
    FOR SELECT 
    TO authenticated
    USING (
        user_id = auth.uid()::text 
        OR user_id IS NULL
    );

-- Policy 3: Allow users to update their own loans (for status updates, etc.)
CREATE POLICY "Users can update own loans" ON loans
    FOR UPDATE 
    TO authenticated
    USING (user_id = auth.uid()::text)
    WITH CHECK (user_id = auth.uid()::text);

-- Policy 4: Allow anonymous users to insert loans (for guest applications)
CREATE POLICY "Anonymous users can insert loans" ON loans
    FOR INSERT 
    TO anon
    WITH CHECK (true);

-- Policy 5: Allow service role full access (for admin operations)
CREATE POLICY "Service role can manage all loans" ON loans
    FOR ALL 
    TO service_role
    USING (true)
    WITH CHECK (true);

-- Policy 6: Allow merchants to read loans associated with them
-- Note: loans table has merchant_id, not product_id
-- Product loans are stored in product_loans table separately
-- merchant_id is TEXT, auth.uid() is UUID, so convert UUID to text
CREATE POLICY "Merchants can read loans for their products" ON loans
    FOR SELECT 
    TO authenticated
    USING (
        merchant_id = auth.uid()::text
        OR merchant_id IS NULL  -- Allow reading loans with no merchant_id
    );

-- Policy 7: Allow NBFC admins to read and update all loans
-- Note: users.id could be UUID or TEXT depending on schema, so convert both to text
CREATE POLICY "NBFC admins can manage all loans" ON loans
    FOR ALL 
    TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM users 
            WHERE id::text = auth.uid()::text 
            AND role = 'nbfc_admin'
        )
    )
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM users 
            WHERE id::text = auth.uid()::text 
            AND role = 'nbfc_admin'
        )
    );

-- Step 5: Create permissive RLS policies for loan_documents table

-- Policy 1: Allow authenticated users to insert loan documents
CREATE POLICY "Authenticated users can insert loan documents" ON loan_documents
    FOR INSERT 
    TO authenticated
    WITH CHECK (true);

-- Policy 2: Allow users to read documents for their loans
CREATE POLICY "Users can read own loan documents" ON loan_documents
    FOR SELECT 
    TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM loans 
            WHERE loans.id = loan_documents.loan_id 
            AND loans.user_id = auth.uid()::text
        )
    );

-- Policy 3: Allow service role full access
CREATE POLICY "Service role can manage all loan documents" ON loan_documents
    FOR ALL 
    TO service_role
    USING (true)
    WITH CHECK (true);

-- Policy 4: Allow anonymous users to insert documents
CREATE POLICY "Anonymous users can insert loan documents" ON loan_documents
    FOR INSERT 
    TO anon
    WITH CHECK (true);

-- Step 6: Grant permissions (ensure these are set)
GRANT ALL ON loans TO authenticated;
GRANT ALL ON loans TO anon;
GRANT ALL ON loans TO service_role;

GRANT ALL ON loan_documents TO authenticated;
GRANT ALL ON loan_documents TO anon;
GRANT ALL ON loan_documents TO service_role;

-- Step 7: Verify RLS is enabled and policies are created
SELECT 
    'loans' as table_name,
    CASE 
        WHEN rowsecurity = true THEN '✅ RLS is ENABLED'
        ELSE '❌ RLS is DISABLED'
    END as rls_status,
    COUNT(*) as policy_count
FROM pg_tables 
LEFT JOIN pg_policies ON pg_policies.tablename = 'loans'
WHERE schemaname = 'public' AND tablename = 'loans'
GROUP BY rowsecurity;

SELECT 
    'loan_documents' as table_name,
    CASE 
        WHEN rowsecurity = true THEN '✅ RLS is ENABLED'
        ELSE '❌ RLS is DISABLED'
    END as rls_status,
    COUNT(*) as policy_count
FROM pg_tables 
LEFT JOIN pg_policies ON pg_policies.tablename = 'loan_documents'
WHERE schemaname = 'public' AND tablename = 'loan_documents'
GROUP BY rowsecurity;

-- Show all policies created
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
    AND (tablename = 'loans' OR tablename = 'loan_documents')
ORDER BY tablename, policyname;

-- Step 8: Verify the fix
SELECT 
    '✅ RLS fix completed' as status,
    'Permissive RLS policies created for loans table' as note;

