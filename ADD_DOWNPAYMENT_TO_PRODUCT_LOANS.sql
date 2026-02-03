-- Add downpayment columns to product_loans table
-- Run this in Supabase SQL Editor to add downpayment tracking for admin viewing

-- Add downpayment_percentage column (if it doesn't exist)
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'product_loans' 
        AND column_name = 'downpayment_percentage'
    ) THEN
        ALTER TABLE product_loans 
        ADD COLUMN downpayment_percentage NUMERIC DEFAULT 0;
        
        COMMENT ON COLUMN product_loans.downpayment_percentage IS 'Downpayment percentage selected by user (e.g., 10, 20, 30, 40, 50)';
    END IF;
END $$;

-- Add downpayment_amount column (if it doesn't exist)
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'product_loans' 
        AND column_name = 'downpayment_amount'
    ) THEN
        ALTER TABLE product_loans 
        ADD COLUMN downpayment_amount NUMERIC DEFAULT 0;
        
        COMMENT ON COLUMN product_loans.downpayment_amount IS 'Calculated downpayment amount in rupees (Product Price * Downpayment Percentage / 100)';
    END IF;
END $$;

-- Verify the columns were added
SELECT 
    '✅ Downpayment columns added to product_loans table' as status,
    column_name,
    data_type,
    is_nullable,
    column_default
FROM information_schema.columns
WHERE table_schema = 'public'
    AND table_name = 'product_loans'
    AND column_name IN ('downpayment_percentage', 'downpayment_amount')
ORDER BY column_name;














