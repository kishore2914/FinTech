-- Ensure loan_documents table supports both general and product loans
-- Run this in Supabase SQL Editor
-- This script ensures the loan_documents table has all necessary columns and constraints

-- Step 1: Ensure loan_documents table exists
CREATE TABLE IF NOT EXISTS loan_documents (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    loan_id UUID NOT NULL,
    document_type TEXT NOT NULL,
    file_name TEXT NOT NULL,
    file_path TEXT NOT NULL,
    file_size INTEGER,
    uploaded_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    loan_type TEXT CHECK (loan_type IN ('general', 'product'))
);

-- Step 1a: Update document_type constraint to include all document types
DO $$
DECLARE
    r RECORD;
BEGIN
    -- First, drop existing constraint if it exists
    -- Drop all document_type related constraints
    FOR r IN (
        SELECT constraint_name 
        FROM information_schema.table_constraints 
        WHERE constraint_schema = 'public' 
        AND table_name = 'loan_documents' 
        AND constraint_name LIKE '%document_type%'
    ) LOOP
        EXECUTE format('ALTER TABLE loan_documents DROP CONSTRAINT IF EXISTS %I', r.constraint_name);
        RAISE NOTICE '✅ Dropped constraint: %', r.constraint_name;
    END LOOP;
    
    -- Update any invalid document_type values to 'other' (safest default)
    UPDATE loan_documents 
    SET document_type = 'other'
    WHERE document_type NOT IN ('aadhaar', 'pan', 'salary_slip', 'bank_statement', 'passport_photo', 'address_proof', 'appraisal_slip', 'utility_bill', 'income_proof', 'other')
       OR document_type IS NULL;
    
    IF FOUND THEN
        RAISE NOTICE '✅ Updated invalid document_type values to ''other''';
    END IF;
    
    -- Now add the new constraint with all document types
    ALTER TABLE loan_documents 
    ADD CONSTRAINT loan_documents_document_type_check 
    CHECK (document_type IN ('aadhaar', 'pan', 'salary_slip', 'bank_statement', 'passport_photo', 'address_proof', 'appraisal_slip', 'utility_bill', 'income_proof', 'other'));
    
    RAISE NOTICE '✅ Added updated document_type constraint';
END $$;

-- Step 2: Add loan_type column if it doesn't exist
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loan_documents' 
        AND column_name = 'loan_type'
    ) THEN
        ALTER TABLE public.loan_documents 
        ADD COLUMN loan_type TEXT CHECK (loan_type IN ('general', 'product'));
        RAISE NOTICE '✅ Added loan_type column';
    ELSE
        RAISE NOTICE 'ℹ️ loan_type column already exists';
    END IF;
END $$;

-- Step 3: Update existing records to have loan_type = 'general' (default) if NULL
UPDATE public.loan_documents 
SET loan_type = 'general' 
WHERE loan_type IS NULL;

-- Step 4: Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_loan_documents_loan_id ON loan_documents(loan_id);
CREATE INDEX IF NOT EXISTS idx_loan_documents_loan_type ON loan_documents(loan_type);
CREATE INDEX IF NOT EXISTS idx_loan_documents_document_type ON loan_documents(document_type);

-- Step 5: Grant permissions
GRANT ALL ON loan_documents TO authenticated;
GRANT ALL ON loan_documents TO anon;
GRANT ALL ON loan_documents TO service_role;

-- Step 6: Disable RLS (since using local auth)
ALTER TABLE loan_documents DISABLE ROW LEVEL SECURITY;

-- Step 7: Verify the table structure
SELECT 
    '✅ loan_documents table verified' as status,
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns
WHERE table_schema = 'public'
    AND table_name = 'loan_documents'
ORDER BY ordinal_position;

-- Step 8: Show summary
SELECT 
    '✅ Schema verification complete' as status,
    COUNT(*) as total_documents,
    COUNT(CASE WHEN loan_type = 'general' THEN 1 END) as general_loan_documents,
    COUNT(CASE WHEN loan_type = 'product' THEN 1 END) as product_loan_documents,
    COUNT(CASE WHEN loan_type IS NULL THEN 1 END) as documents_without_type
FROM loan_documents;

