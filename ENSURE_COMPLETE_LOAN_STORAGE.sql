-- Complete Setup for Loan Storage
-- This ensures all user details and documents are properly stored
-- Run this in Supabase SQL Editor

-- ============================================
-- STEP 1: Ensure loans table exists with all required fields
-- ============================================
-- This creates a flexible loans table that works with the application code
CREATE TABLE IF NOT EXISTS loans (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id TEXT NOT NULL,
    merchant_id TEXT,
    
    -- Name fields (support both formats)
    name TEXT,  -- For simple format
    first_name TEXT,  -- For detailed format
    last_name TEXT,
    applicant_name TEXT,  -- Alternative field name
    
    -- Contact fields (support both formats)
    email TEXT,  -- For simple format
    email_id TEXT,  -- For detailed format
    phone TEXT,  -- For simple format
    mobile_primary TEXT,  -- For detailed format
    mobile_alternative TEXT,
    
    -- Address fields
    address TEXT,
    applicant_address TEXT,
    pin_code TEXT,
    pincode TEXT,  -- Alternative field name
    
    -- Personal details
    date_of_birth DATE,
    father_mother_spouse_name TEXT,
    gender TEXT,
    marital_status TEXT,
    
    -- Identification
    aadhaar_number TEXT,
    pan_number TEXT,
    
    -- Employment
    occupation TEXT,
    employment_type TEXT,
    monthly_income NUMERIC,
    
    -- Loan details
    loan_amount NUMERIC NOT NULL DEFAULT 0,
    tenure_months INTEGER,
    tenure INTEGER,  -- Alternative field name
    loan_purpose TEXT,
    processing_fee NUMERIC DEFAULT 0,
    interest_scheme TEXT DEFAULT 'Standard',
    gold_price_lock_date DATE,
    
    -- Bank details
    bank_name TEXT,
    account_number TEXT,
    ifsc_code TEXT,
    
    -- References (optional, with defaults)
    reference1_name TEXT DEFAULT 'Not provided',
    reference1_address TEXT DEFAULT 'Not provided',
    reference1_contact TEXT DEFAULT '0000000000',
    reference1_relationship TEXT DEFAULT 'Friend',
    reference2_name TEXT DEFAULT 'Not provided',
    reference2_address TEXT DEFAULT 'Not provided',
    reference2_contact TEXT DEFAULT '0000000000',
    reference2_relationship TEXT DEFAULT 'Friend',
    
    -- Status and metadata
    status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected', 'processing', 'completed', 'Accepted', 'Pending', 'Rejected', 'Loan Disbursed')),
    application_type TEXT,
    product_name TEXT,
    who_referred TEXT,
    introduced_by TEXT,
    declaration_accepted BOOLEAN DEFAULT false,
    documents_uploaded BOOLEAN DEFAULT false,
    documents_uploaded_at TIMESTAMP WITH TIME ZONE,
    
    -- Timestamps
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================
-- STEP 2: Ensure product_loans table exists with all required fields
-- ============================================
-- This is already created, but ensure it has all fields
CREATE TABLE IF NOT EXISTS product_loans (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id TEXT NOT NULL,
    merchant_id TEXT,
    
    -- Name fields
    first_name TEXT NOT NULL,
    last_name TEXT NOT NULL,
    
    -- Contact fields
    email_id TEXT NOT NULL,
    mobile_primary TEXT NOT NULL,
    mobile_alternative TEXT,
    
    -- Address fields
    address TEXT NOT NULL,
    pin_code TEXT NOT NULL,
    date_of_birth DATE NOT NULL,
    father_mother_spouse_name TEXT NOT NULL,
    
    -- Identification
    aadhaar_number TEXT NOT NULL,
    pan_number TEXT NOT NULL,
    gender TEXT NOT NULL DEFAULT 'Male',
    marital_status TEXT NOT NULL DEFAULT 'Single',
    
    -- Employment
    occupation TEXT NOT NULL,
    monthly_income NUMERIC,
    employment_type TEXT,
    loan_purpose TEXT,
    
    -- Loan details
    loan_amount NUMERIC NOT NULL,
    tenure INTEGER NOT NULL,
    processing_fee NUMERIC NOT NULL DEFAULT 0,
    interest_scheme TEXT NOT NULL DEFAULT 'Standard',
    gold_price_lock_date DATE NOT NULL,
    
    -- References
    reference1_name TEXT NOT NULL DEFAULT 'Not provided',
    reference1_address TEXT NOT NULL DEFAULT 'Not provided',
    reference1_contact TEXT NOT NULL DEFAULT '0000000000',
    reference1_relationship TEXT NOT NULL DEFAULT 'Friend',
    reference2_name TEXT NOT NULL DEFAULT 'Not provided',
    reference2_address TEXT NOT NULL DEFAULT 'Not provided',
    reference2_contact TEXT NOT NULL DEFAULT '0000000000',
    reference2_relationship TEXT NOT NULL DEFAULT 'Friend',
    
    -- Bank details
    bank_name TEXT,
    account_number TEXT,
    ifsc_code TEXT,
    
    -- Product-specific fields
    product_id UUID,
    product_name TEXT NOT NULL,
    product_image_url TEXT NOT NULL,
    product_price NUMERIC NOT NULL,
    product_category TEXT,
    
    -- Status and metadata
    status TEXT NOT NULL DEFAULT 'Pending',
    declaration_accepted BOOLEAN NOT NULL DEFAULT false,
    introduced_by TEXT,
    documents_uploaded BOOLEAN DEFAULT false,
    documents_uploaded_at TIMESTAMP WITH TIME ZONE,
    
    -- Timestamps
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================
-- STEP 3: Ensure loan_documents table exists with all fields
-- ============================================
CREATE TABLE IF NOT EXISTS loan_documents (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    loan_id UUID NOT NULL,
    loan_type TEXT CHECK (loan_type IN ('general', 'product')),
    document_type TEXT NOT NULL,
    file_name TEXT NOT NULL,
    file_path TEXT NOT NULL,  -- Stores the Supabase Storage URL
    file_url TEXT,  -- Alternative field name
    file_size INTEGER,
    uploaded_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================
-- STEP 4: Update document_type constraint to include all types
-- ============================================
DO $$
DECLARE
    r RECORD;
BEGIN
    -- Drop existing constraint if it exists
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
    
    -- Update any invalid document_type values
    UPDATE loan_documents 
    SET document_type = 'other'
    WHERE document_type NOT IN ('aadhaar', 'pan', 'salary_slip', 'bank_statement', 'passport_photo', 'address_proof', 'appraisal_slip', 'utility_bill', 'income_proof', 'other')
       OR document_type IS NULL;
    
    -- Add new constraint with all document types
    ALTER TABLE loan_documents 
    ADD CONSTRAINT loan_documents_document_type_check 
    CHECK (document_type IN ('aadhaar', 'pan', 'salary_slip', 'bank_statement', 'passport_photo', 'address_proof', 'appraisal_slip', 'utility_bill', 'income_proof', 'other'));
    
    RAISE NOTICE '✅ Added updated document_type constraint';
END $$;

-- ============================================
-- STEP 5: Add loan_type column if it doesn't exist
-- ============================================
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loan_documents' 
        AND column_name = 'loan_type'
    ) THEN
        ALTER TABLE loan_documents 
        ADD COLUMN loan_type TEXT CHECK (loan_type IN ('general', 'product'));
        RAISE NOTICE '✅ Added loan_type column';
    ELSE
        RAISE NOTICE 'ℹ️ loan_type column already exists';
    END IF;
END $$;

-- ============================================
-- STEP 6: Create indexes for performance
-- ============================================
CREATE INDEX IF NOT EXISTS idx_loans_user_id ON loans(user_id);
CREATE INDEX IF NOT EXISTS idx_loans_status ON loans(status);
CREATE INDEX IF NOT EXISTS idx_loans_email ON loans(email);
CREATE INDEX IF NOT EXISTS idx_loans_email_id ON loans(email_id);
CREATE INDEX IF NOT EXISTS idx_loans_created_at ON loans(created_at);

CREATE INDEX IF NOT EXISTS idx_product_loans_user_id ON product_loans(user_id);
CREATE INDEX IF NOT EXISTS idx_product_loans_status ON product_loans(status);
CREATE INDEX IF NOT EXISTS idx_product_loans_product_id ON product_loans(product_id);
CREATE INDEX IF NOT EXISTS idx_product_loans_created_at ON product_loans(created_at);

CREATE INDEX IF NOT EXISTS idx_loan_documents_loan_id ON loan_documents(loan_id);
CREATE INDEX IF NOT EXISTS idx_loan_documents_loan_type ON loan_documents(loan_type);
CREATE INDEX IF NOT EXISTS idx_loan_documents_document_type ON loan_documents(document_type);

-- ============================================
-- STEP 7: Grant permissions
-- ============================================
GRANT ALL ON loans TO authenticated;
GRANT ALL ON loans TO anon;
GRANT ALL ON loans TO service_role;

GRANT ALL ON product_loans TO authenticated;
GRANT ALL ON product_loans TO anon;
GRANT ALL ON product_loans TO service_role;

GRANT ALL ON loan_documents TO authenticated;
GRANT ALL ON loan_documents TO anon;
GRANT ALL ON loan_documents TO service_role;

-- ============================================
-- STEP 8: Disable RLS (since using local auth)
-- ============================================
ALTER TABLE loans DISABLE ROW LEVEL SECURITY;
ALTER TABLE product_loans DISABLE ROW LEVEL SECURITY;
ALTER TABLE loan_documents DISABLE ROW LEVEL SECURITY;

-- ============================================
-- STEP 9: Verify Storage Bucket exists
-- ============================================
-- Note: You need to create the 'loan_documents' bucket in Supabase Storage manually
-- Go to Storage > Create Bucket > Name: 'loan_documents' > Public: Yes

-- ============================================
-- STEP 10: Verification Queries
-- ============================================
SELECT 
    '✅ Schema verification complete' as status,
    (SELECT COUNT(*) FROM information_schema.columns WHERE table_name = 'loans') as loans_columns,
    (SELECT COUNT(*) FROM information_schema.columns WHERE table_name = 'product_loans') as product_loans_columns,
    (SELECT COUNT(*) FROM information_schema.columns WHERE table_name = 'loan_documents') as loan_documents_columns;

-- Show sample data structure
SELECT 
    'Sample loan structure' as info,
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns
WHERE table_schema = 'public'
    AND table_name = 'loans'
ORDER BY ordinal_position
LIMIT 20;

SELECT 
    'Sample product_loan structure' as info,
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns
WHERE table_schema = 'public'
    AND table_name = 'product_loans'
ORDER BY ordinal_position
LIMIT 20;

SELECT 
    'Sample loan_documents structure' as info,
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns
WHERE table_schema = 'public'
    AND table_name = 'loan_documents'
ORDER BY ordinal_position;

















