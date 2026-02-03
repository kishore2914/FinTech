-- Alter loans table to add missing columns
-- Run this in Supabase SQL Editor if loans table already exists but is missing columns

-- Step 1: Add missing columns if they don't exist
DO $$
BEGIN
    -- Add account_number if it doesn't exist
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loans' 
        AND column_name = 'account_number'
    ) THEN
        ALTER TABLE loans ADD COLUMN account_number TEXT;
        RAISE NOTICE 'Added account_number column';
    END IF;

    -- Add bank_name if it doesn't exist
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loans' 
        AND column_name = 'bank_name'
    ) THEN
        ALTER TABLE loans ADD COLUMN bank_name TEXT;
        RAISE NOTICE 'Added bank_name column';
    END IF;

    -- Add ifsc_code if it doesn't exist
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loans' 
        AND column_name = 'ifsc_code'
    ) THEN
        ALTER TABLE loans ADD COLUMN ifsc_code TEXT;
        RAISE NOTICE 'Added ifsc_code column';
    END IF;

    -- Add name if it doesn't exist
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loans' 
        AND column_name = 'name'
    ) THEN
        ALTER TABLE loans ADD COLUMN name TEXT;
        RAISE NOTICE 'Added name column';
    END IF;

    -- Add email if it doesn't exist
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loans' 
        AND column_name = 'email'
    ) THEN
        ALTER TABLE loans ADD COLUMN email TEXT;
        RAISE NOTICE 'Added email column';
    END IF;

    -- Add phone if it doesn't exist
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loans' 
        AND column_name = 'phone'
    ) THEN
        ALTER TABLE loans ADD COLUMN phone TEXT;
        RAISE NOTICE 'Added phone column';
    END IF;

    -- Add address if it doesn't exist
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loans' 
        AND column_name = 'address'
    ) THEN
        ALTER TABLE loans ADD COLUMN address TEXT;
        RAISE NOTICE 'Added address column';
    END IF;

    -- Add applicant_address if it doesn't exist
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loans' 
        AND column_name = 'applicant_address'
    ) THEN
        ALTER TABLE loans ADD COLUMN applicant_address TEXT;
        RAISE NOTICE 'Added applicant_address column';
    END IF;

    -- Add monthly_income if it doesn't exist
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loans' 
        AND column_name = 'monthly_income'
    ) THEN
        ALTER TABLE loans ADD COLUMN monthly_income NUMERIC;
        RAISE NOTICE 'Added monthly_income column';
    END IF;

    -- Add occupation if it doesn't exist
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loans' 
        AND column_name = 'occupation'
    ) THEN
        ALTER TABLE loans ADD COLUMN occupation TEXT;
        RAISE NOTICE 'Added occupation column';
    END IF;

    -- Add employment_type if it doesn't exist
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loans' 
        AND column_name = 'employment_type'
    ) THEN
        ALTER TABLE loans ADD COLUMN employment_type TEXT;
        RAISE NOTICE 'Added employment_type column';
    END IF;

    -- Add loan_purpose if it doesn't exist
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loans' 
        AND column_name = 'loan_purpose'
    ) THEN
        ALTER TABLE loans ADD COLUMN loan_purpose TEXT;
        RAISE NOTICE 'Added loan_purpose column';
    END IF;

    -- Add tenure_months if it doesn't exist
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loans' 
        AND column_name = 'tenure_months'
    ) THEN
        ALTER TABLE loans ADD COLUMN tenure_months INTEGER;
        RAISE NOTICE 'Added tenure_months column';
    END IF;

    -- Add pan_number if it doesn't exist
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loans' 
        AND column_name = 'pan_number'
    ) THEN
        ALTER TABLE loans ADD COLUMN pan_number TEXT;
        RAISE NOTICE 'Added pan_number column';
    END IF;

    -- Add aadhaar_number if it doesn't exist
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loans' 
        AND column_name = 'aadhaar_number'
    ) THEN
        ALTER TABLE loans ADD COLUMN aadhaar_number TEXT;
        RAISE NOTICE 'Added aadhaar_number column';
    END IF;

    -- Add status if it doesn't exist
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loans' 
        AND column_name = 'status'
    ) THEN
        ALTER TABLE loans ADD COLUMN status TEXT DEFAULT 'pending';
        RAISE NOTICE 'Added status column';
    END IF;

    -- Add application_type if it doesn't exist
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loans' 
        AND column_name = 'application_type'
    ) THEN
        ALTER TABLE loans ADD COLUMN application_type TEXT;
        RAISE NOTICE 'Added application_type column';
    END IF;

    -- Add product_name if it doesn't exist
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loans' 
        AND column_name = 'product_name'
    ) THEN
        ALTER TABLE loans ADD COLUMN product_name TEXT;
        RAISE NOTICE 'Added product_name column';
    END IF;

    -- Add who_referred if it doesn't exist
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loans' 
        AND column_name = 'who_referred'
    ) THEN
        ALTER TABLE loans ADD COLUMN who_referred TEXT;
        RAISE NOTICE 'Added who_referred column';
    END IF;

    -- Add merchant_id if it doesn't exist
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loans' 
        AND column_name = 'merchant_id'
    ) THEN
        ALTER TABLE loans ADD COLUMN merchant_id TEXT;
        RAISE NOTICE 'Added merchant_id column';
    END IF;

    -- Add loan_amount if it doesn't exist
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loans' 
        AND column_name = 'loan_amount'
    ) THEN
        ALTER TABLE loans ADD COLUMN loan_amount NUMERIC NOT NULL DEFAULT 0;
        RAISE NOTICE 'Added loan_amount column';
    END IF;

    -- Add user_id if it doesn't exist
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loans' 
        AND column_name = 'user_id'
    ) THEN
        ALTER TABLE loans ADD COLUMN user_id TEXT NOT NULL DEFAULT '';
        RAISE NOTICE 'Added user_id column';
    END IF;

    -- Add created_at if it doesn't exist
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loans' 
        AND column_name = 'created_at'
    ) THEN
        ALTER TABLE loans ADD COLUMN created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW();
        RAISE NOTICE 'Added created_at column';
    END IF;

    -- Add updated_at if it doesn't exist
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loans' 
        AND column_name = 'updated_at'
    ) THEN
        ALTER TABLE loans ADD COLUMN updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW();
        RAISE NOTICE 'Added updated_at column';
    END IF;

    RAISE NOTICE '✅ All missing columns added successfully';
END $$;

-- Step 2: Create loan_documents table if it doesn't exist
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

-- Step 3: Grant permissions
GRANT ALL ON loans TO authenticated;
GRANT ALL ON loans TO anon;
GRANT ALL ON loans TO service_role;

GRANT ALL ON loan_documents TO authenticated;
GRANT ALL ON loan_documents TO anon;
GRANT ALL ON loan_documents TO service_role;

-- Step 4: Disable RLS
ALTER TABLE loans DISABLE ROW LEVEL SECURITY;
ALTER TABLE loan_documents DISABLE ROW LEVEL SECURITY;

-- Step 5: Show current table structure
SELECT 
    'Current loans table structure' as info,
    column_name,
    data_type,
    is_nullable,
    column_default
FROM information_schema.columns
WHERE table_schema = 'public'
    AND table_name = 'loans'
ORDER BY ordinal_position;























