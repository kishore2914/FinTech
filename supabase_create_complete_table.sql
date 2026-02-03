-- Create Complete Loan Applications Table
-- This script creates a table with all the columns the app needs
-- Run this in your Supabase SQL Editor

-- Drop existing table if it exists (be careful if you have data!)
DROP TABLE IF EXISTS loan_applications CASCADE;

-- Create the complete loan_applications table with all required columns
CREATE TABLE loan_applications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id TEXT NOT NULL,
    loan_amount NUMERIC,
    tenure INTEGER,
    pan_number TEXT,
    aadhaar_number TEXT,
    bank_name TEXT,
    account_number TEXT,
    ifsc_code TEXT,
    status TEXT DEFAULT 'pending',
    product_id TEXT,
    merchant_id TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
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

-- Enable Row Level Security
ALTER TABLE loan_applications ENABLE ROW LEVEL SECURITY;

-- Create RLS policies
CREATE POLICY "Users can insert their own loan applications" ON loan_applications
    FOR INSERT WITH CHECK (auth.uid()::text = user_id);

CREATE POLICY "Users can view their own loan applications" ON loan_applications
    FOR SELECT USING (auth.uid()::text = user_id);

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
    tenure,
    pan_number,
    aadhaar_number,
    bank_name,
    account_number,
    ifsc_code,
    status
) VALUES (
    'test-user-123',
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
SELECT * FROM loan_applications WHERE user_id = 'test-user-123';























