-- Complete Loan Applications Table Schema
-- This script creates a comprehensive loan_applications table that works with the Flutter app
-- Run this in your Supabase SQL Editor

-- Drop existing table if it exists (be careful if you have data!)
DROP TABLE IF EXISTS loan_applications CASCADE;

-- Create the complete loan_applications table with all possible fields
CREATE TABLE loan_applications (
    -- Primary key
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    
    -- User information
    user_id TEXT NOT NULL,
    applicant_name TEXT NOT NULL,
    email TEXT NOT NULL,
    phone TEXT,
    phone_number TEXT, -- Alternative column name
    address TEXT,
    residential_address TEXT, -- Alternative column name
    
    -- Financial information
    monthly_income NUMERIC,
    income NUMERIC, -- Alternative column name
    loan_amount NUMERIC,
    amount NUMERIC, -- Alternative column name
    occupation TEXT,
    profession TEXT, -- Alternative column name
    employment_type TEXT,
    employment_status TEXT, -- Alternative column name
    
    -- Loan details
    loan_purpose TEXT,
    purpose TEXT, -- Alternative column name
    tenure_months INTEGER,
    tenure INTEGER, -- Alternative column name
    
    -- Identity documents
    pan_number TEXT,
    pan TEXT, -- Alternative column name
    aadhaar_number TEXT,
    aadhaar TEXT, -- Alternative column name
    
    -- Banking information
    bank_name TEXT,
    bank TEXT, -- Alternative column name
    account_number TEXT,
    account_no TEXT, -- Alternative column name
    ifsc_code TEXT,
    ifsc TEXT, -- Alternative column name
    
    -- Application metadata
    status TEXT DEFAULT 'pending',
    application_type TEXT,
    who_referred TEXT,
    referred_by TEXT, -- Alternative column name
    product_id TEXT,
    merchant_id TEXT,
    
    -- Timestamps
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    approved_at TIMESTAMP WITH TIME ZONE,
    rejected_at TIMESTAMP WITH TIME ZONE
);

-- Create indexes for performance
CREATE INDEX idx_loan_applications_user_id ON loan_applications(user_id);
CREATE INDEX idx_loan_applications_status ON loan_applications(status);
CREATE INDEX idx_loan_applications_merchant_id ON loan_applications(merchant_id);
CREATE INDEX idx_loan_applications_created_at ON loan_applications(created_at);
CREATE INDEX idx_loan_applications_email ON loan_applications(email);

-- Grant permissions
GRANT ALL ON loan_applications TO authenticated;
GRANT ALL ON loan_applications TO anon;
GRANT ALL ON loan_applications TO service_role;

-- Enable Row Level Security (RLS)
ALTER TABLE loan_applications ENABLE ROW LEVEL SECURITY;

-- Create RLS policies
-- Allow authenticated users to insert their own applications
CREATE POLICY "Users can insert their own loan applications" ON loan_applications
    FOR INSERT WITH CHECK (auth.uid()::text = user_id);

-- Allow authenticated users to view their own applications
CREATE POLICY "Users can view their own loan applications" ON loan_applications
    FOR SELECT USING (auth.uid()::text = user_id);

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
    applicant_name, 
    email, 
    phone, 
    loan_amount, 
    status
) VALUES (
    'test-user-123',
    'Test Applicant',
    'test@example.com',
    '9876543210',
    50000,
    'pending'
);

-- Verify the test record was inserted
SELECT * FROM loan_applications WHERE email = 'test@example.com';























