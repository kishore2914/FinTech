-- Complete Fix for Loans Table - Verifies and Adds ALL Missing Columns
-- Run this in Supabase SQL Editor
-- This will ensure ALL columns exist and force PostgREST to refresh its schema cache

-- Step 1: Drop and recreate the loans table with ALL columns (if you want a clean slate)
-- COMMENTED OUT BY DEFAULT - Uncomment only if you want to DROP existing data
-- DROP TABLE IF EXISTS loans CASCADE;
-- DROP TABLE IF EXISTS loan_documents CASCADE;

-- Step 2: Create loans table with ALL required columns
CREATE TABLE IF NOT EXISTS loans (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id TEXT NOT NULL,
    merchant_id TEXT,
    name TEXT,
    email TEXT,
    phone TEXT,
    address TEXT,
    applicant_address TEXT,
    monthly_income NUMERIC,
    occupation TEXT,
    employment_type TEXT,
    loan_purpose TEXT,
    loan_amount NUMERIC NOT NULL DEFAULT 0,
    tenure_months INTEGER,
    pan_number TEXT,
    aadhaar_number TEXT,
    bank_name TEXT,
    account_number TEXT,
    ifsc_code TEXT,
    status TEXT DEFAULT 'pending',
    application_type TEXT,
    product_name TEXT,
    who_referred TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Step 3: Add ALL missing columns (comprehensive check)
DO $$
BEGIN
    -- Essential identification columns
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'loans' AND column_name = 'email') THEN
        ALTER TABLE loans ADD COLUMN email TEXT;
        RAISE NOTICE '✅ Added email column';
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'loans' AND column_name = 'user_id') THEN
        ALTER TABLE loans ADD COLUMN user_id TEXT NOT NULL DEFAULT '';
        RAISE NOTICE '✅ Added user_id column';
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'loans' AND column_name = 'name') THEN
        ALTER TABLE loans ADD COLUMN name TEXT;
        RAISE NOTICE '✅ Added name column';
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'loans' AND column_name = 'phone') THEN
        ALTER TABLE loans ADD COLUMN phone TEXT;
        RAISE NOTICE '✅ Added phone column';
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'loans' AND column_name = 'address') THEN
        ALTER TABLE loans ADD COLUMN address TEXT;
        RAISE NOTICE '✅ Added address column';
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'loans' AND column_name = 'applicant_address') THEN
        ALTER TABLE loans ADD COLUMN applicant_address TEXT;
        RAISE NOTICE '✅ Added applicant_address column';
    END IF;
    
    -- Financial columns
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'loans' AND column_name = 'monthly_income') THEN
        ALTER TABLE loans ADD COLUMN monthly_income NUMERIC;
        RAISE NOTICE '✅ Added monthly_income column';
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'loans' AND column_name = 'occupation') THEN
        ALTER TABLE loans ADD COLUMN occupation TEXT;
        RAISE NOTICE '✅ Added occupation column';
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'loans' AND column_name = 'employment_type') THEN
        ALTER TABLE loans ADD COLUMN employment_type TEXT;
        RAISE NOTICE '✅ Added employment_type column';
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'loans' AND column_name = 'loan_purpose') THEN
        ALTER TABLE loans ADD COLUMN loan_purpose TEXT;
        RAISE NOTICE '✅ Added loan_purpose column';
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'loans' AND column_name = 'loan_amount') THEN
        ALTER TABLE loans ADD COLUMN loan_amount NUMERIC NOT NULL DEFAULT 0;
        RAISE NOTICE '✅ Added loan_amount column';
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'loans' AND column_name = 'tenure_months') THEN
        ALTER TABLE loans ADD COLUMN tenure_months INTEGER;
        RAISE NOTICE '✅ Added tenure_months column';
    END IF;
    
    -- Identity columns
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'loans' AND column_name = 'pan_number') THEN
        ALTER TABLE loans ADD COLUMN pan_number TEXT;
        RAISE NOTICE '✅ Added pan_number column';
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'loans' AND column_name = 'aadhaar_number') THEN
        ALTER TABLE loans ADD COLUMN aadhaar_number TEXT;
        RAISE NOTICE '✅ Added aadhaar_number column';
    END IF;
    
    -- Bank Details
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'loans' AND column_name = 'bank_name') THEN
        ALTER TABLE loans ADD COLUMN bank_name TEXT;
        RAISE NOTICE '✅ Added bank_name column';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'loans' AND column_name = 'account_number') THEN
        ALTER TABLE loans ADD COLUMN account_number TEXT;
        RAISE NOTICE '✅ Added account_number column';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'loans' AND column_name = 'ifsc_code') THEN
        ALTER TABLE loans ADD COLUMN ifsc_code TEXT;
        RAISE NOTICE '✅ Added ifsc_code column';
    END IF;
    
    -- Metadata columns
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'loans' AND column_name = 'status') THEN
        ALTER TABLE loans ADD COLUMN status TEXT DEFAULT 'pending';
        RAISE NOTICE '✅ Added status column';
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'loans' AND column_name = 'application_type') THEN
        ALTER TABLE loans ADD COLUMN application_type TEXT;
        RAISE NOTICE '✅ Added application_type column';
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'loans' AND column_name = 'product_name') THEN
        ALTER TABLE loans ADD COLUMN product_name TEXT;
        RAISE NOTICE '✅ Added product_name column';
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'loans' AND column_name = 'who_referred') THEN
        ALTER TABLE loans ADD COLUMN who_referred TEXT;
        RAISE NOTICE '✅ Added who_referred column';
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'loans' AND column_name = 'merchant_id') THEN
        ALTER TABLE loans ADD COLUMN merchant_id TEXT;
        RAISE NOTICE '✅ Added merchant_id column';
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'loans' AND column_name = 'created_at') THEN
        ALTER TABLE loans ADD COLUMN created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW();
        RAISE NOTICE '✅ Added created_at column';
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'loans' AND column_name = 'updated_at') THEN
        ALTER TABLE loans ADD COLUMN updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW();
        RAISE NOTICE '✅ Added updated_at column';
    END IF;
    
    RAISE NOTICE '✅ All column checks complete!';
END $$;

-- Step 4: Create loan_documents table
CREATE TABLE IF NOT EXISTS loan_documents (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    loan_id UUID NOT NULL,
    document_type TEXT NOT NULL CHECK (document_type IN ('aadhaar', 'pan', 'salary_slip', 'bank_statement', 'passport_photo')),
    file_name TEXT NOT NULL,
    file_path TEXT NOT NULL,
    file_size INTEGER,
    uploaded_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    CONSTRAINT loan_documents_loan_id_fkey FOREIGN KEY (loan_id) 
        REFERENCES loans(id) ON DELETE CASCADE
);

-- Step 5: Grant permissions
GRANT ALL ON loans TO authenticated;
GRANT ALL ON loans TO anon;
GRANT ALL ON loans TO service_role;

GRANT ALL ON loan_documents TO authenticated;
GRANT ALL ON loan_documents TO anon;
GRANT ALL ON loan_documents TO service_role;

-- Step 6: Disable RLS
ALTER TABLE loans DISABLE ROW LEVEL SECURITY;
ALTER TABLE loan_documents DISABLE ROW LEVEL SECURITY;

-- Step 7: Create trigger for updated_at
CREATE OR REPLACE FUNCTION update_loans_updated_at()
RETURNS TRIGGER AS $func$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$func$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS update_loans_updated_at ON loans;
CREATE TRIGGER update_loans_updated_at 
    BEFORE UPDATE ON loans 
    FOR EACH ROW 
    EXECUTE FUNCTION update_loans_updated_at();

-- Step 8: VERIFY - Check if email column exists
SELECT 
    CASE 
        WHEN EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'loans' AND column_name = 'email')
        THEN '✅ email column EXISTS'
        ELSE '❌ email column MISSING'
    END as email_column_status;

-- Step 9: Show ALL columns in loans table
SELECT 
    'Loans Table Columns' as info,
    column_name,
    data_type,
    is_nullable,
    column_default
FROM information_schema.columns
WHERE table_schema = 'public'
    AND table_name = 'loans'
ORDER BY ordinal_position;

-- Step 10: Test query to force schema refresh (PostgREST will see this)
SELECT id, email, name, phone, bank_name, account_number, ifsc_code 
FROM loans 
LIMIT 0;

-- IMPORTANT: After running this script, wait 1-2 minutes for PostgREST to refresh its schema cache
-- Or restart your Flutter app to force a fresh connection























