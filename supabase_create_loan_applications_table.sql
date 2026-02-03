-- Create/Update Loan Applications Table
-- Run this in your Supabase SQL Editor to create the complete loan_applications table

-- Drop existing table if it exists (be careful if you have data!)
DROP TABLE IF EXISTS loan_applications CASCADE;

-- Create the complete loan_applications table
CREATE TABLE loan_applications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id TEXT NOT NULL,
    applicant_name TEXT NOT NULL,
    email TEXT NOT NULL,
    phone TEXT,
    address TEXT,
    monthly_income NUMERIC,
    occupation TEXT,
    loan_amount NUMERIC,
    loan_purpose TEXT,
    employment_type TEXT,
    tenure_months INTEGER,
    pan_number TEXT,
    aadhaar_number TEXT,
    bank_name TEXT,
    account_number TEXT,
    ifsc_code TEXT,
    status TEXT DEFAULT 'pending',
    application_type TEXT,
    who_referred TEXT,
    product_id TEXT,
    merchant_id TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create indexes for performance
CREATE INDEX idx_loan_applications_user_id ON loan_applications(user_id);
CREATE INDEX idx_loan_applications_status ON loan_applications(status);
CREATE INDEX idx_loan_applications_merchant_id ON loan_applications(merchant_id);

-- Grant permissions
GRANT ALL ON loan_applications TO authenticated;
GRANT ALL ON loan_applications TO anon;
GRANT ALL ON loan_applications TO service_role;

-- Test the table structure
SELECT column_name, data_type, is_nullable 
FROM information_schema.columns 
WHERE table_name = 'loan_applications' 
ORDER BY ordinal_position;























