-- Master Setup Script for Jewel Finance App
-- This script runs all necessary setup scripts in the correct order
-- Run this in your Supabase SQL Editor to set up everything at once

-- ============================================
-- STEP 1: User Authentication Setup
-- ============================================
-- Fix RLS policies for user_profiles to allow signup and login
DO $$
DECLARE
    r RECORD;
BEGIN
    -- Drop all existing policies on user_profiles
    FOR r IN
        SELECT policyname
        FROM pg_policies
        WHERE schemaname = 'public' AND tablename = 'user_profiles'
    LOOP
        EXECUTE format('DROP POLICY IF EXISTS %I ON user_profiles', r.policyname);
    END LOOP;
    RAISE NOTICE '✅ Dropped existing policies on user_profiles';
END $$;

-- Create permissive policies for user_profiles
CREATE POLICY "Allow insert for all users" ON user_profiles
    FOR INSERT
    TO authenticated, anon
    WITH CHECK (true);

CREATE POLICY "Allow select for authenticated users" ON user_profiles
    FOR SELECT
    TO authenticated
    USING (true);

CREATE POLICY "Allow update for authenticated users" ON user_profiles
    FOR UPDATE
    TO authenticated
    USING (true)
    WITH CHECK (true);

CREATE POLICY "Allow all for service_role" ON user_profiles
    FOR ALL
    TO service_role
    USING (true)
    WITH CHECK (true);

GRANT ALL ON TABLE public.user_profiles TO authenticated;
GRANT ALL ON TABLE public.user_profiles TO anon;
GRANT ALL ON TABLE public.user_profiles TO service_role;

DO $$
BEGIN
    ALTER TABLE public.user_profiles DISABLE ROW LEVEL SECURITY;
    RAISE NOTICE '✅ User profiles RLS configured';
END $$;

-- ============================================
-- STEP 2: Cart Setup
-- ============================================
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT policyname
        FROM pg_policies
        WHERE schemaname = 'public' AND tablename = 'cart'
    LOOP
        EXECUTE format('DROP POLICY IF EXISTS %I ON cart', r.policyname);
    END LOOP;
    RAISE NOTICE '✅ Dropped existing policies on cart';
END $$;

DO $$
BEGIN
    ALTER TABLE cart DISABLE ROW LEVEL SECURITY;
    RAISE NOTICE '✅ Cart RLS configured';
END $$;

GRANT ALL ON TABLE public.cart TO authenticated;
GRANT ALL ON TABLE public.cart TO anon;
GRANT ALL ON TABLE public.cart TO service_role;

-- ============================================
-- STEP 3: Loans Setup
-- ============================================
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT policyname
        FROM pg_policies
        WHERE schemaname = 'public' AND tablename = 'loans'
    LOOP
        EXECUTE format('DROP POLICY IF EXISTS %I ON loans', r.policyname);
    END LOOP;
    
    FOR r IN
        SELECT policyname
        FROM pg_policies
        WHERE schemaname = 'public' AND tablename = 'product_loans'
    LOOP
        EXECUTE format('DROP POLICY IF EXISTS %I ON product_loans', r.policyname);
    END LOOP;
    
    FOR r IN
        SELECT policyname
        FROM pg_policies
        WHERE schemaname = 'public' AND tablename = 'loan_documents'
    LOOP
        EXECUTE format('DROP POLICY IF EXISTS %I ON loan_documents', r.policyname);
    END LOOP;
    
    RAISE NOTICE '✅ Dropped existing policies on loans tables';
END $$;

DO $$
BEGIN
    ALTER TABLE loans DISABLE ROW LEVEL SECURITY;
    ALTER TABLE product_loans DISABLE ROW LEVEL SECURITY;
    ALTER TABLE loan_documents DISABLE ROW LEVEL SECURITY;
    RAISE NOTICE '✅ Loans RLS configured';
END $$;

GRANT ALL ON TABLE public.loans TO authenticated;
GRANT ALL ON TABLE public.loans TO anon;
GRANT ALL ON TABLE public.loans TO service_role;

GRANT ALL ON TABLE public.product_loans TO authenticated;
GRANT ALL ON TABLE public.product_loans TO anon;
GRANT ALL ON TABLE public.product_loans TO service_role;

GRANT ALL ON TABLE public.loan_documents TO authenticated;
GRANT ALL ON TABLE public.loan_documents TO anon;
GRANT ALL ON TABLE public.loan_documents TO service_role;

-- ============================================
-- STEP 4: Loan Documents Foreign Key Fix
-- ============================================
-- Drop existing foreign key constraint
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 
        FROM information_schema.table_constraints 
        WHERE constraint_schema = 'public' 
        AND table_name = 'loan_documents' 
        AND constraint_name = 'loan_documents_loan_id_fkey'
    ) THEN
        ALTER TABLE public.loan_documents 
        DROP CONSTRAINT loan_documents_loan_id_fkey;
        RAISE NOTICE '✅ Dropped existing foreign key constraint';
    END IF;
END $$;

-- Add loan_type column if it doesn't exist
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 
        FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loan_documents' 
        AND column_name = 'loan_type'
    ) THEN
        ALTER TABLE public.loan_documents 
        ADD COLUMN loan_type TEXT CHECK (loan_type IN ('general', 'product'));
        RAISE NOTICE '✅ Added loan_type column';
    END IF;
END $$;

-- Create validation function
CREATE OR REPLACE FUNCTION validate_loan_document_loan_id()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.loan_type IS NULL THEN
        IF EXISTS (SELECT 1 FROM public.product_loans WHERE id = NEW.loan_id) THEN
            NEW.loan_type := 'product';
        ELSIF EXISTS (SELECT 1 FROM public.loans WHERE id = NEW.loan_id) THEN
            NEW.loan_type := 'general';
        ELSE
            RAISE EXCEPTION 'loan_id % does not exist in either loans or product_loans table', NEW.loan_id;
        END IF;
    ELSIF NEW.loan_type = 'product' THEN
        IF NOT EXISTS (SELECT 1 FROM public.product_loans WHERE id = NEW.loan_id) THEN
            RAISE EXCEPTION 'loan_id % does not exist in product_loans table', NEW.loan_id;
        END IF;
    ELSE
        IF NOT EXISTS (SELECT 1 FROM public.loans WHERE id = NEW.loan_id) THEN
            RAISE EXCEPTION 'loan_id % does not exist in loans table', NEW.loan_id;
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Create trigger
DROP TRIGGER IF EXISTS validate_loan_document_loan_id_trigger ON public.loan_documents;
CREATE TRIGGER validate_loan_document_loan_id_trigger
    BEFORE INSERT OR UPDATE ON public.loan_documents
    FOR EACH ROW
    EXECUTE FUNCTION validate_loan_document_loan_id();

DO $$
BEGIN
    RAISE NOTICE '✅ Loan documents foreign key configured';
END $$;

-- ============================================
-- STEP 5: Refresh PostgREST Schema Cache
-- ============================================
NOTIFY pgrst, 'reload schema';

-- ============================================
-- STEP 6: Verification
-- ============================================
SELECT 
    '✅ Setup Complete!' as status,
    'All RLS policies configured, foreign keys fixed, ready for APK build' as message;

SELECT
    tablename,
    CASE
        WHEN rowsecurity = true THEN 'RLS ENABLED'
        ELSE 'RLS DISABLED ✅'
    END as rls_status
FROM pg_tables
WHERE schemaname = 'public' 
    AND tablename IN ('user_profiles', 'cart', 'loans', 'product_loans', 'loan_documents')
ORDER BY tablename;

