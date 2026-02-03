-- Setup loan_applications table with all required columns
-- Run this in your Supabase SQL Editor

-- Drop and recreate loan_applications table with all required columns
DROP TABLE IF EXISTS loan_applications CASCADE;

CREATE TABLE loan_applications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id TEXT NOT NULL REFERENCES users(id),
    applicant_name TEXT NOT NULL,
    email TEXT NOT NULL,
    phone TEXT NOT NULL,
    address TEXT NOT NULL,
    monthly_income DECIMAL(15,2) NOT NULL,
    occupation TEXT NOT NULL,
    loan_amount DECIMAL(15,2) NOT NULL,
    loan_purpose TEXT,
    employment_type TEXT NOT NULL,
    tenure_months INTEGER NOT NULL,
    pan_number TEXT NOT NULL,
    aadhaar_number TEXT NOT NULL,
    bank_name TEXT NOT NULL,
    account_number TEXT NOT NULL,
    ifsc_code TEXT NOT NULL,
    product_id UUID REFERENCES products(id),
    merchant_id TEXT REFERENCES users(id),
    application_type TEXT NOT NULL CHECK (application_type IN ('referral', 'direct_finance')),
    who_referred TEXT REFERENCES users(id),
    status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected', 'active', 'completed')),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_loan_applications_user_id ON loan_applications(user_id);
CREATE INDEX IF NOT EXISTS idx_loan_applications_status ON loan_applications(status);
CREATE INDEX IF NOT EXISTS idx_loan_applications_merchant_id ON loan_applications(merchant_id);
CREATE INDEX IF NOT EXISTS idx_loan_applications_application_type ON loan_applications(application_type);
CREATE INDEX IF NOT EXISTS idx_loan_applications_who_referred ON loan_applications(who_referred);

-- Create trigger for updated_at
CREATE OR REPLACE FUNCTION update_loan_applications_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

CREATE TRIGGER update_loan_applications_updated_at 
    BEFORE UPDATE ON loan_applications
    FOR EACH ROW EXECUTE FUNCTION update_loan_applications_updated_at();

-- Grant permissions
GRANT ALL ON loan_applications TO authenticated;
GRANT ALL ON loan_applications TO anon;

-- Enable RLS
ALTER TABLE loan_applications ENABLE ROW LEVEL SECURITY;

-- Create RLS policies
-- Users can read their own applications
CREATE POLICY "Users can read own applications" ON loan_applications
    FOR SELECT USING (user_id = auth.uid()::text);

-- Users can create their own applications
CREATE POLICY "Users can create own applications" ON loan_applications
    FOR INSERT WITH CHECK (user_id = auth.uid()::text);

-- Merchants can read applications they referred
CREATE POLICY "Merchants can read referred applications" ON loan_applications
    FOR SELECT USING (who_referred = auth.uid()::text);

-- NBFC admins can read all applications
CREATE POLICY "NBFC admins can read all applications" ON loan_applications
    FOR SELECT USING (
        EXISTS (
            SELECT 1 FROM users 
            WHERE id = auth.uid() AND role = 'nbfc_admin'
        )
    );

-- Super admins can manage all applications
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

