-- Create product_loans table for storing loan applications from product purchases via finance option
-- Run this in Supabase SQL Editor
-- This table stores loan applications specifically for products purchased through the finance option

-- Step 1: Create product_loans table
CREATE TABLE IF NOT EXISTS product_loans (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    
    -- Loan application fields (similar to loans table)
    user_id TEXT NOT NULL,
    first_name TEXT NOT NULL,
    last_name TEXT NOT NULL,
    email_id TEXT NOT NULL,
    mobile_primary TEXT NOT NULL,
    mobile_alternative TEXT,
    address TEXT NOT NULL,
    pin_code TEXT NOT NULL,
    date_of_birth DATE NOT NULL,
    father_mother_spouse_name TEXT NOT NULL,
    aadhaar_number TEXT NOT NULL,
    pan_number TEXT NOT NULL,
    gender TEXT NOT NULL DEFAULT 'Male',
    marital_status TEXT NOT NULL DEFAULT 'Single',
    occupation TEXT NOT NULL,
    monthly_income NUMERIC,
    employment_type TEXT,
    loan_purpose TEXT,
    loan_amount NUMERIC NOT NULL,
    tenure INTEGER NOT NULL,
    processing_fee NUMERIC NOT NULL DEFAULT 0,
    status TEXT NOT NULL DEFAULT 'Pending',
    declaration_accepted BOOLEAN NOT NULL DEFAULT false,
    interest_scheme TEXT NOT NULL DEFAULT 'Standard',
    gold_price_lock_date DATE NOT NULL,
    
    -- Reference fields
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
    product_id UUID,  -- Reference to products table
    product_name TEXT NOT NULL,
    product_image_url TEXT NOT NULL,  -- Product image URL
    product_price NUMERIC NOT NULL,
    product_category TEXT,
    merchant_id TEXT,  -- Merchant who owns the product
    
    -- Metadata
    introduced_by TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    -- Foreign key constraint (optional, if products table exists)
    CONSTRAINT product_loans_product_id_fkey FOREIGN KEY (product_id) 
        REFERENCES products(id) ON DELETE SET NULL
);

-- Step 2: Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_product_loans_user_id ON product_loans(user_id);
CREATE INDEX IF NOT EXISTS idx_product_loans_product_id ON product_loans(product_id);
CREATE INDEX IF NOT EXISTS idx_product_loans_merchant_id ON product_loans(merchant_id);
CREATE INDEX IF NOT EXISTS idx_product_loans_status ON product_loans(status);
CREATE INDEX IF NOT EXISTS idx_product_loans_email_id ON product_loans(email_id);
CREATE INDEX IF NOT EXISTS idx_product_loans_created_at ON product_loans(created_at);

-- Step 3: Create trigger for updated_at
CREATE OR REPLACE FUNCTION update_product_loans_updated_at()
RETURNS TRIGGER AS $func$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$func$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS update_product_loans_updated_at ON product_loans;
CREATE TRIGGER update_product_loans_updated_at 
    BEFORE UPDATE ON product_loans 
    FOR EACH ROW 
    EXECUTE FUNCTION update_product_loans_updated_at();

-- Step 4: Grant permissions
GRANT ALL ON product_loans TO authenticated;
GRANT ALL ON product_loans TO anon;
GRANT ALL ON product_loans TO service_role;

-- Step 5: Disable RLS (since using local auth)
ALTER TABLE product_loans DISABLE ROW LEVEL SECURITY;

-- Step 6: Verify the table was created
SELECT 
    '✅ Product_loans table created successfully' as status,
    COUNT(*) as column_count
FROM information_schema.columns 
WHERE table_schema = 'public' 
    AND table_name = 'product_loans';

-- Step 7: Show table structure
SELECT 
    'product_loans' as table_name,
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns
WHERE table_schema = 'public'
    AND table_name = 'product_loans'
ORDER BY ordinal_position;






















