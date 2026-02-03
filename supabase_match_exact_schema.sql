-- Match Exact Loan Applications Table Schema
-- This script creates a table that matches your exact Supabase schema
-- Run this in your Supabase SQL Editor

-- Drop existing table if it exists (be careful if you have data!)
DROP TABLE IF EXISTS loan_applications CASCADE;

-- Create the exact loan_applications table matching your schema
CREATE TABLE loan_applications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID,
    product_id UUID,
    loan_amount NUMERIC,
    tenure_month INTEGER,
    pan_number TEXT,
    aadhaar_numl TEXT, -- Note: keeping the typo as in your schema
    bank_name TEXT,
    account_numl TEXT, -- Note: keeping the typo as in your schema
    ifsc_code TEXT,
    status TEXT DEFAULT 'pending',
    rejection_reas TEXT, -- Note: keeping the typo as in your schema
    merchant_id UUID,
    approved_by UUID,
    approved_at TIMESTAMP,
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
);

-- Create indexes for performance
CREATE INDEX idx_loan_applications_user_id ON loan_applications(user_id);
CREATE INDEX idx_loan_applications_status ON loan_applications(status);
CREATE INDEX idx_loan_applications_merchant_id ON loan_applications(merchant_id);
CREATE INDEX idx_loan_applications_created_at ON loan_applications(created_at);

-- Grant permissions
GRANT ALL ON loan_applications TO authenticated;
GRANT ALL ON loan_applications TO anon;
GRANT ALL ON loan_applications TO service_role;

-- Enable Row Level Security (RLS)
ALTER TABLE loan_applications ENABLE ROW LEVEL SECURITY;

-- Create RLS policies
-- Allow authenticated users to insert their own applications
CREATE POLICY "Users can insert their own loan applications" ON loan_applications
    FOR INSERT WITH CHECK (auth.uid() = user_id);

-- Allow authenticated users to view their own applications
CREATE POLICY "Users can view their own loan applications" ON loan_applications
    FOR SELECT USING (auth.uid() = user_id);

-- Allow service role to do everything (for admin access)
CREATE POLICY "Service role can do everything" ON loan_applications
    FOR ALL USING (auth.role() = 'service_role');

-- Test the table structure
SELECT column_name, data_type, is_nullable 
FROM information_schema.columns 
WHERE table_name = 'loan_applications' 
ORDER BY ordinal_position;

-- Insert a test record to verify everything works
INSERT INTO loan_applications (
    user_id, 
    loan_amount, 
    tenure_month,
    pan_number,
    aadhaar_numl,
    bank_name,
    account_numl,
    ifsc_code,
    status
) VALUES (
    gen_random_uuid(),
    50000,
    12,
    'ABCDE1234F',
    '123456789012',
    'State Bank of India',
    '1234567890',
    'SBIN0001234',
    'pending'
);

-- Verify the test record was inserted
SELECT * FROM loan_applications ORDER BY created_at DESC LIMIT 1;























