-- Add interest_rate column to product_loans table
-- Run this in Supabase SQL Editor

-- Step 1: Add interest_rate column if it doesn't exist
ALTER TABLE product_loans 
ADD COLUMN IF NOT EXISTS interest_rate DECIMAL(5,2) DEFAULT 12.0;

-- Step 2: Update existing records to have a default interest rate if NULL
UPDATE product_loans 
SET interest_rate = 12.0 
WHERE interest_rate IS NULL;

-- Step 3: Create index for better performance
CREATE INDEX IF NOT EXISTS idx_product_loans_interest_rate ON product_loans(interest_rate);

-- Step 4: Verify the column was added
SELECT 
    column_name,
    data_type,
    is_nullable,
    column_default
FROM information_schema.columns
WHERE table_schema = 'public'
    AND table_name = 'product_loans'
    AND column_name = 'interest_rate';




