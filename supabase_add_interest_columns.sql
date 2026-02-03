-- Add Interest Rate and Processing Fee Columns to Products Table
-- Run this in your Supabase SQL Editor

-- Add interest_rate column if it doesn't exist
ALTER TABLE products ADD COLUMN IF NOT EXISTS interest_rate DECIMAL(5,2) DEFAULT 10.0;

-- Add processing_fee_rate column if it doesn't exist
ALTER TABLE products ADD COLUMN IF NOT EXISTS processing_fee_rate DECIMAL(5,2) DEFAULT 2.0;

-- Update existing products to have default values
UPDATE products 
SET 
    interest_rate = 10.0,
    processing_fee_rate = 2.0
WHERE interest_rate IS NULL OR processing_fee_rate IS NULL;

-- Create indexes for the new columns for better performance
CREATE INDEX IF NOT EXISTS idx_products_interest_rate ON products(interest_rate);
CREATE INDEX IF NOT EXISTS idx_products_processing_fee_rate ON products(processing_fee_rate);

-- Verify the columns were added successfully
SELECT column_name, data_type, is_nullable, column_default
FROM information_schema.columns 
WHERE table_name = 'products' 
AND column_name IN ('interest_rate', 'processing_fee_rate')
ORDER BY column_name;

-- Test insert with new columns
INSERT INTO products (
    merchant_id, 
    name, 
    description, 
    category, 
    price, 
    stock, 
    interest_rate, 
    processing_fee_rate
) VALUES (
    'test-merchant-id',
    'Test Product',
    'Test Description',
    'Test Category',
    100.00,
    10,
    12.5,
    2.5
) ON CONFLICT DO NOTHING;

-- Clean up test data
DELETE FROM products WHERE name = 'Test Product';

-- Show final table structure
SELECT column_name, data_type, is_nullable, column_default
FROM information_schema.columns 
WHERE table_name = 'products' 
ORDER BY ordinal_position;




























