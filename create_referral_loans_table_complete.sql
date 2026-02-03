-- Create referral_loans table for merchant referrals
-- This table contains all the fields you specified

-- Drop existing table if it exists
DROP TABLE IF EXISTS public.referral_loans CASCADE;

-- Create the referral_loans table with all required fields
CREATE TABLE public.referral_loans (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    
    -- Merchant who referred the loan (connected to merchants table)
    merchant_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
    
    -- Applicant Information (exactly as you specified)
    applicant_name TEXT NOT NULL,
    applicant_email TEXT NOT NULL,
    applicant_phone TEXT NOT NULL,
    applicant_address TEXT,
    
    -- Financial Information
    monthly_income DECIMAL(10,2),
    occupation TEXT,
    
    -- Identity Documents
    pan_number TEXT,
    aadhaar_number TEXT,
    
    -- Banking Information
    bank_name TEXT,
    account_number TEXT,
    ifsc_code TEXT,
    
    -- Loan Details
    requested_loan_amount DECIMAL(10,2) NOT NULL,
    tenure_months INTEGER NOT NULL,
    calculated_emi DECIMAL(10,2), -- EMI based on loan amount and tenure
    interest_rate DECIMAL(5,2) DEFAULT 0.0, -- 0% APR for referrals
    
    -- Document URLs (all the documents you specified)
    aadhaar_document_url TEXT,
    pan_document_url TEXT,
    salary_slip_document_url TEXT,
    bank_statement_document_url TEXT,
    
    -- Status and tracking
    status TEXT DEFAULT 'pending' NOT NULL, -- pending, approved, rejected
    rejection_reason TEXT,
    approved_by UUID REFERENCES auth.users(id),
    approved_at TIMESTAMP WITH TIME ZONE,
    
    -- Timestamps
    created_at TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL
);

-- Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_referral_loans_merchant_id ON public.referral_loans (merchant_id);
CREATE INDEX IF NOT EXISTS idx_referral_loans_status ON public.referral_loans (status);
CREATE INDEX IF NOT EXISTS idx_referral_loans_created_at ON public.referral_loans (created_at);

-- Enable Row Level Security
ALTER TABLE public.referral_loans ENABLE ROW LEVEL SECURITY;

-- RLS Policies for referral_loans table

-- Allow merchants to insert their own referrals
CREATE POLICY "Merchants can insert their own referrals" ON public.referral_loans
FOR INSERT WITH CHECK (auth.uid() = merchant_id);

-- Allow merchants to view their own referrals
CREATE POLICY "Merchants can view their own referrals" ON public.referral_loans
FOR SELECT USING (auth.uid() = merchant_id);

-- Allow NBFC admins to view all referrals
CREATE POLICY "NBFC admins can view all referrals" ON public.referral_loans
FOR SELECT USING (EXISTS (SELECT 1 FROM public.users WHERE id = auth.uid() AND role = 'nbfc_admin'));

-- Allow NBFC admins to update referral status
CREATE POLICY "NBFC admins can update referral status" ON public.referral_loans
FOR UPDATE USING (EXISTS (SELECT 1 FROM public.users WHERE id = auth.uid() AND role = 'nbfc_admin'));

-- Set up trigger for updated_at
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER set_updated_at_trigger
BEFORE UPDATE ON public.referral_loans
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- Create a view for easy querying with merchant information
CREATE OR REPLACE VIEW referral_loans_with_merchants AS
SELECT 
    rl.*,
    u.full_name as merchant_name,
    u.email as merchant_email,
    u.phone as merchant_phone
FROM referral_loans rl
LEFT JOIN users u ON rl.merchant_id = u.id;

-- Grant access to the view
GRANT SELECT ON referral_loans_with_merchants TO authenticated;




















