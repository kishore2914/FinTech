-- Fix loan_applications table schema to match the application requirements
-- This script ensures all required columns exist with correct names

-- First, let's check what columns currently exist
SELECT column_name, data_type, is_nullable 
FROM information_schema.columns 
WHERE table_name = 'loan_applications' 
ORDER BY ordinal_position;

-- Add missing columns if they don't exist
ALTER TABLE loan_applications 
ADD COLUMN IF NOT EXISTS applicant_name TEXT,
ADD COLUMN IF NOT EXISTS applicant_email TEXT,
ADD COLUMN IF NOT EXISTS applicant_phone TEXT,
ADD COLUMN IF NOT EXISTS loan_amount DECIMAL(15,2),
ADD COLUMN IF NOT EXISTS tenure_months INTEGER,
ADD COLUMN IF NOT EXISTS pan_number TEXT,
ADD COLUMN IF NOT EXISTS aadhaar_number TEXT,
ADD COLUMN IF NOT EXISTS bank_name TEXT,
ADD COLUMN IF NOT EXISTS account_number TEXT,
ADD COLUMN IF NOT EXISTS ifsc_code TEXT,
ADD COLUMN IF NOT EXISTS status TEXT DEFAULT 'pending',
ADD COLUMN IF NOT EXISTS merchant_id TEXT,
ADD COLUMN IF NOT EXISTS created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW();

-- Update existing records to have default values for new columns
UPDATE loan_applications 
SET 
  applicant_name = COALESCE(applicant_name, 'Unknown Applicant'),
  applicant_email = COALESCE(applicant_email, 'unknown@example.com'),
  applicant_phone = COALESCE(applicant_phone, '0000000000'),
  status = COALESCE(status, 'pending')
WHERE applicant_name IS NULL OR applicant_email IS NULL OR applicant_phone IS NULL OR status IS NULL;

-- Add constraints for data integrity
ALTER TABLE loan_applications 
ALTER COLUMN applicant_name SET NOT NULL,
ALTER COLUMN applicant_email SET NOT NULL,
ALTER COLUMN applicant_phone SET NOT NULL,
ALTER COLUMN loan_amount SET NOT NULL,
ALTER COLUMN tenure_months SET NOT NULL,
ALTER COLUMN pan_number SET NOT NULL,
ALTER COLUMN aadhaar_number SET NOT NULL,
ALTER COLUMN bank_name SET NOT NULL,
ALTER COLUMN account_number SET NOT NULL,
ALTER COLUMN ifsc_code SET NOT NULL,
ALTER COLUMN status SET NOT NULL;

-- Add email validation constraint
ALTER TABLE loan_applications 
ADD CONSTRAINT IF NOT EXISTS check_applicant_email_format 
CHECK (applicant_email ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$');

-- Add phone validation constraint (basic 10+ digits)
ALTER TABLE loan_applications 
ADD CONSTRAINT IF NOT EXISTS check_applicant_phone_format 
CHECK (applicant_phone ~ '^[0-9]{10,15}$');

-- Add status constraint
ALTER TABLE loan_applications 
ADD CONSTRAINT IF NOT EXISTS check_status_values 
CHECK (status IN ('pending', 'approved', 'rejected', 'active', 'completed'));

-- Create indexes for better performance
CREATE INDEX IF NOT EXISTS idx_loan_applications_applicant_email 
ON loan_applications(applicant_email);

CREATE INDEX IF NOT EXISTS idx_loan_applications_applicant_phone 
ON loan_applications(applicant_phone);

CREATE INDEX IF NOT EXISTS idx_loan_applications_status 
ON loan_applications(status);

CREATE INDEX IF NOT EXISTS idx_loan_applications_merchant_id 
ON loan_applications(merchant_id);

CREATE INDEX IF NOT EXISTS idx_loan_applications_created_at 
ON loan_applications(created_at);

-- Update the updated_at trigger
CREATE OR REPLACE FUNCTION update_loan_applications_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

-- Drop existing trigger if it exists
DROP TRIGGER IF EXISTS update_loan_applications_updated_at ON loan_applications;

-- Create the trigger
CREATE TRIGGER update_loan_applications_updated_at 
    BEFORE UPDATE ON loan_applications
    FOR EACH ROW EXECUTE FUNCTION update_loan_applications_updated_at();

-- Grant permissions
GRANT ALL ON loan_applications TO authenticated;
GRANT ALL ON loan_applications TO anon;

-- Enable RLS
ALTER TABLE loan_applications ENABLE ROW LEVEL SECURITY;

-- Create RLS policies
-- Drop existing policies first
DROP POLICY IF EXISTS "Users can read own applications" ON loan_applications;
DROP POLICY IF EXISTS "Users can create own applications" ON loan_applications;
DROP POLICY IF EXISTS "Merchants can read referred applications" ON loan_applications;
DROP POLICY IF EXISTS "NBFC admins can read all applications" ON loan_applications;
DROP POLICY IF EXISTS "Super admins can manage all applications" ON loan_applications;

-- Create new RLS policies
CREATE POLICY "Users can read own applications" ON loan_applications
    FOR SELECT USING (user_id = auth.uid()::text);

CREATE POLICY "Users can create own applications" ON loan_applications
    FOR INSERT WITH CHECK (user_id = auth.uid()::text);

CREATE POLICY "Merchants can read referred applications" ON loan_applications
    FOR SELECT USING (merchant_id = auth.uid()::text);

CREATE POLICY "NBFC admins can read all applications" ON loan_applications
    FOR SELECT USING (
        EXISTS (
            SELECT 1 FROM users 
            WHERE id = auth.uid() AND role = 'nbfc_admin'
        )
    );

CREATE POLICY "NBFC admins can update applications" ON loan_applications
    FOR UPDATE USING (
        EXISTS (
            SELECT 1 FROM users 
            WHERE id = auth.uid() AND role = 'nbfc_admin'
        )
    );

CREATE POLICY "Super admins can manage all applications" ON loan_applications
    FOR ALL USING (
        EXISTS (
            SELECT 1 FROM users 
            WHERE id = auth.uid() AND role = 'super_admin'
        )
    );

-- Test the table structure
SELECT column_name, data_type, is_nullable 
FROM information_schema.columns 
WHERE table_name = 'loan_applications' 
ORDER BY ordinal_position;

-- First, let's check what columns currently exist
SELECT column_name, data_type, is_nullable 
FROM information_schema.columns 
WHERE table_name = 'loan_applications' 
ORDER BY ordinal_position;

-- Add missing columns if they don't exist
ALTER TABLE loan_applications 
ADD COLUMN IF NOT EXISTS applicant_name TEXT,
ADD COLUMN IF NOT EXISTS applicant_email TEXT,
ADD COLUMN IF NOT EXISTS applicant_phone TEXT,
ADD COLUMN IF NOT EXISTS loan_amount DECIMAL(15,2),
ADD COLUMN IF NOT EXISTS tenure_months INTEGER,
ADD COLUMN IF NOT EXISTS pan_number TEXT,
ADD COLUMN IF NOT EXISTS aadhaar_number TEXT,
ADD COLUMN IF NOT EXISTS bank_name TEXT,
ADD COLUMN IF NOT EXISTS account_number TEXT,
ADD COLUMN IF NOT EXISTS ifsc_code TEXT,
ADD COLUMN IF NOT EXISTS status TEXT DEFAULT 'pending',
ADD COLUMN IF NOT EXISTS merchant_id TEXT,
ADD COLUMN IF NOT EXISTS created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW();

-- Update existing records to have default values for new columns
UPDATE loan_applications 
SET 
  applicant_name = COALESCE(applicant_name, 'Unknown Applicant'),
  applicant_email = COALESCE(applicant_email, 'unknown@example.com'),
  applicant_phone = COALESCE(applicant_phone, '0000000000'),
  status = COALESCE(status, 'pending')
WHERE applicant_name IS NULL OR applicant_email IS NULL OR applicant_phone IS NULL OR status IS NULL;

-- Add constraints for data integrity
ALTER TABLE loan_applications 
ALTER COLUMN applicant_name SET NOT NULL,
ALTER COLUMN applicant_email SET NOT NULL,
ALTER COLUMN applicant_phone SET NOT NULL,
ALTER COLUMN loan_amount SET NOT NULL,
ALTER COLUMN tenure_months SET NOT NULL,
ALTER COLUMN pan_number SET NOT NULL,
ALTER COLUMN aadhaar_number SET NOT NULL,
ALTER COLUMN bank_name SET NOT NULL,
ALTER COLUMN account_number SET NOT NULL,
ALTER COLUMN ifsc_code SET NOT NULL,
ALTER COLUMN status SET NOT NULL;

-- Add email validation constraint
ALTER TABLE loan_applications 
ADD CONSTRAINT IF NOT EXISTS check_applicant_email_format 
CHECK (applicant_email ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$');

-- Add phone validation constraint (basic 10+ digits)
ALTER TABLE loan_applications 
ADD CONSTRAINT IF NOT EXISTS check_applicant_phone_format 
CHECK (applicant_phone ~ '^[0-9]{10,15}$');

-- Add status constraint
ALTER TABLE loan_applications 
ADD CONSTRAINT IF NOT EXISTS check_status_values 
CHECK (status IN ('pending', 'approved', 'rejected', 'active', 'completed'));

-- Create indexes for better performance
CREATE INDEX IF NOT EXISTS idx_loan_applications_applicant_email 
ON loan_applications(applicant_email);

CREATE INDEX IF NOT EXISTS idx_loan_applications_applicant_phone 
ON loan_applications(applicant_phone);

CREATE INDEX IF NOT EXISTS idx_loan_applications_status 
ON loan_applications(status);

CREATE INDEX IF NOT EXISTS idx_loan_applications_merchant_id 
ON loan_applications(merchant_id);

CREATE INDEX IF NOT EXISTS idx_loan_applications_created_at 
ON loan_applications(created_at);

-- Update the updated_at trigger
CREATE OR REPLACE FUNCTION update_loan_applications_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

-- Drop existing trigger if it exists
DROP TRIGGER IF EXISTS update_loan_applications_updated_at ON loan_applications;

-- Create the trigger
CREATE TRIGGER update_loan_applications_updated_at 
    BEFORE UPDATE ON loan_applications
    FOR EACH ROW EXECUTE FUNCTION update_loan_applications_updated_at();

-- Grant permissions
GRANT ALL ON loan_applications TO authenticated;
GRANT ALL ON loan_applications TO anon;

-- Enable RLS
ALTER TABLE loan_applications ENABLE ROW LEVEL SECURITY;

-- Create RLS policies
-- Drop existing policies first
DROP POLICY IF EXISTS "Users can read own applications" ON loan_applications;
DROP POLICY IF EXISTS "Users can create own applications" ON loan_applications;
DROP POLICY IF EXISTS "Merchants can read referred applications" ON loan_applications;
DROP POLICY IF EXISTS "NBFC admins can read all applications" ON loan_applications;
DROP POLICY IF EXISTS "Super admins can manage all applications" ON loan_applications;

-- Create new RLS policies
CREATE POLICY "Users can read own applications" ON loan_applications
    FOR SELECT USING (user_id = auth.uid()::text);

CREATE POLICY "Users can create own applications" ON loan_applications
    FOR INSERT WITH CHECK (user_id = auth.uid()::text);

CREATE POLICY "Merchants can read referred applications" ON loan_applications
    FOR SELECT USING (merchant_id = auth.uid()::text);

CREATE POLICY "NBFC admins can read all applications" ON loan_applications
    FOR SELECT USING (
        EXISTS (
            SELECT 1 FROM users 
            WHERE id = auth.uid() AND role = 'nbfc_admin'
        )
    );

CREATE POLICY "NBFC admins can update applications" ON loan_applications
    FOR UPDATE USING (
        EXISTS (
            SELECT 1 FROM users 
            WHERE id = auth.uid() AND role = 'nbfc_admin'
        )
    );

CREATE POLICY "Super admins can manage all applications" ON loan_applications
    FOR ALL USING (
        EXISTS (
            SELECT 1 FROM users 
            WHERE id = auth.uid() AND role = 'super_admin'
        )
    );

-- Test the table structure
SELECT column_name, data_type, is_nullable 
FROM information_schema.columns 
WHERE table_name = 'loan_applications' 
ORDER BY ordinal_position;

