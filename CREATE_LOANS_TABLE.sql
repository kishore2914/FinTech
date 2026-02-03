-- Create loans table to replace loan_applications
-- Run this in Supabase SQL Editor
-- This table matches the structure expected by the application code
-- Documents are stored separately in loan_documents table

-- Step 1: Drop existing loan_applications table if needed (optional)
-- DROP TABLE IF EXISTS loan_applications CASCADE;

-- Step 2: Create loans table WITHOUT document URL columns
CREATE TABLE IF NOT EXISTS loans (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id TEXT NOT NULL,
    merchant_id TEXT,
    name TEXT,  -- applicant_name / full_name
    email TEXT NOT NULL,
    phone TEXT,
    address TEXT,
    applicant_address TEXT,  -- Alternative field name
    monthly_income NUMERIC,
    occupation TEXT,
    employment_type TEXT,
    loan_purpose TEXT,
    loan_amount NUMERIC NOT NULL,
    tenure_months INTEGER,
    pan_number TEXT,
    aadhaar_number TEXT,
    bank_name TEXT,
    account_number TEXT,
    ifsc_code TEXT,
    status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected', 'processing', 'completed')),
    application_type TEXT,
    product_name TEXT,
    who_referred TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Step 3: Create loan_documents table for storing document URLs
CREATE TABLE IF NOT EXISTS loan_documents (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    loan_id UUID NOT NULL,
    document_type TEXT NOT NULL CHECK (document_type IN ('aadhaar', 'pan', 'salary_slip', 'bank_statement', 'passport_photo')),
    file_name TEXT NOT NULL,
    file_path TEXT NOT NULL,  -- This stores the document URL
    file_size INTEGER,
    uploaded_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    CONSTRAINT loan_documents_loan_id_fkey FOREIGN KEY (loan_id) 
        REFERENCES loans(id) ON DELETE CASCADE
);

-- Step 4: Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_loans_user_id ON loans(user_id);
CREATE INDEX IF NOT EXISTS idx_loans_merchant_id ON loans(merchant_id);
CREATE INDEX IF NOT EXISTS idx_loans_status ON loans(status);
CREATE INDEX IF NOT EXISTS idx_loans_email ON loans(email);
CREATE INDEX IF NOT EXISTS idx_loans_created_at ON loans(created_at);

CREATE INDEX IF NOT EXISTS idx_loan_documents_loan_id ON loan_documents(loan_id);
CREATE INDEX IF NOT EXISTS idx_loan_documents_type ON loan_documents(document_type);

-- Step 5: Create trigger for updated_at on loans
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

-- Step 6: Grant permissions
GRANT ALL ON loans TO authenticated;
GRANT ALL ON loans TO anon;
GRANT ALL ON loans TO service_role;

GRANT ALL ON loan_documents TO authenticated;
GRANT ALL ON loan_documents TO anon;
GRANT ALL ON loan_documents TO service_role;

-- Step 7: Disable RLS (since using local auth)
ALTER TABLE loans DISABLE ROW LEVEL SECURITY;
ALTER TABLE loan_documents DISABLE ROW LEVEL SECURITY;

-- Step 8: Verify the tables were created
SELECT 
    '✅ Loans table created successfully' as status,
    COUNT(*) as column_count
FROM information_schema.columns 
WHERE table_schema = 'public' 
    AND table_name = 'loans';

SELECT 
    '✅ Loan_documents table created successfully' as status,
    COUNT(*) as column_count
FROM information_schema.columns 
WHERE table_schema = 'public' 
    AND table_name = 'loan_documents';

-- Step 9: Show table structures
SELECT 
    'loans' as table_name,
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns
WHERE table_schema = 'public'
    AND table_name = 'loans'
ORDER BY ordinal_position;

SELECT 
    'loan_documents' as table_name,
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns
WHERE table_schema = 'public'
    AND table_name = 'loan_documents'
ORDER BY ordinal_position;
