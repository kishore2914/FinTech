-- Migration Script: Add Interest Rate and Processing Fee Columns
-- Run this in your Supabase SQL Editor to fix the error

-- Step 1: Add the missing columns to the products table
ALTER TABLE products ADD COLUMN IF NOT EXISTS interest_rate DECIMAL(5,2) DEFAULT 10.0;
ALTER TABLE products ADD COLUMN IF NOT EXISTS processing_fee_rate DECIMAL(5,2) DEFAULT 2.0;

-- Step 2: Update existing products to have default values
UPDATE products 
SET 
    interest_rate = 10.0,
    processing_fee_rate = 2.0
WHERE interest_rate IS NULL OR processing_fee_rate IS NULL;

-- Step 3: Create indexes for better performance
CREATE INDEX IF NOT EXISTS idx_products_interest_rate ON products(interest_rate);
CREATE INDEX IF NOT EXISTS idx_products_processing_fee_rate ON products(processing_fee_rate);

-- Step 4: Verify the columns were added
SELECT column_name, data_type, is_nullable, column_default
FROM information_schema.columns 
WHERE table_name = 'products' 
AND column_name IN ('interest_rate', 'processing_fee_rate')
ORDER BY column_name;

-- Step 5: Test the table structure
SELECT * FROM products LIMIT 1;




























