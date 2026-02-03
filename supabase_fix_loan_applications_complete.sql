-- Complete Fix for Loan Applications Table
-- This script ensures all required columns exist in your loan_applications table
-- Run this in your Supabase SQL Editor

-- First, let's see what columns currently exist
SELECT column_name, data_type, is_nullable 
FROM information_schema.columns 
WHERE table_name = 'loan_applications' 
ORDER BY ordinal_position;

-- Add all missing columns that the app needs
ALTER TABLE loan_applications 
ADD COLUMN IF NOT EXISTS user_id TEXT,
ADD COLUMN IF NOT EXISTS loan_amount NUMERIC,
ADD COLUMN IF NOT EXISTS tenure_month INTEGER,
ADD COLUMN IF NOT EXISTS pan_number TEXT,
ADD COLUMN IF NOT EXISTS aadhaar_number TEXT,
ADD COLUMN IF NOT EXISTS bank_name TEXT,
ADD COLUMN IF NOT EXISTS account_number TEXT,
ADD COLUMN IF NOT EXISTS ifsc_code TEXT,
ADD COLUMN IF NOT EXISTS status TEXT DEFAULT 'pending',
ADD COLUMN IF NOT EXISTS product_id TEXT,
ADD COLUMN IF NOT EXISTS merchant_id TEXT,
ADD COLUMN IF NOT EXISTS created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW();

-- Grant permissions
GRANT ALL ON loan_applications TO authenticated;
GRANT ALL ON loan_applications TO anon;
GRANT ALL ON loan_applications TO service_role;

-- Enable Row Level Security
ALTER TABLE loan_applications ENABLE ROW LEVEL SECURITY;

-- Create RLS policies
DROP POLICY IF EXISTS "Users can insert their own loan applications" ON loan_applications;
CREATE POLICY "Users can insert their own loan applications" ON loan_applications
    FOR INSERT WITH CHECK (auth.uid()::text = user_id);

DROP POLICY IF EXISTS "Users can view their own loan applications" ON loan_applications;
CREATE POLICY "Users can view their own loan applications" ON loan_applications
    FOR SELECT USING (auth.uid()::text = user_id);

DROP POLICY IF EXISTS "Service role can do everything" ON loan_applications;
CREATE POLICY "Service role can do everything" ON loan_applications
    FOR ALL USING (auth.role() = 'service_role');

-- Test the final table structure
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























