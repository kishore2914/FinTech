-- Add Making Charge Columns to Products Table
-- Run this in your Supabase SQL Editor to add making charge fields

-- Add making_charge column (absolute value in INR)
ALTER TABLE products ADD COLUMN IF NOT EXISTS making_charge NUMERIC(10, 2);

-- Add making_charge_perc column (percentage of gold value)
ALTER TABLE products ADD COLUMN IF NOT EXISTS making_charge_perc NUMERIC(5, 2);

-- Add making_charges column (alternative name for making_charge)
ALTER TABLE products ADD COLUMN IF NOT EXISTS making_charges NUMERIC(10, 2);

-- Add making_charge_percentage column (alternative name for making_charge_perc)
ALTER TABLE products ADD COLUMN IF NOT EXISTS making_charge_percentage NUMERIC(5, 2);

-- Verify the columns were added
SELECT column_name, data_type, is_nullable, column_default
FROM information_schema.columns 
WHERE table_name = 'products' 
AND column_name LIKE '%making%'
ORDER BY column_name;

-- Example: Update a product with making charge
-- UPDATE products 
-- SET making_charge = 500.00  -- or making_charge_perc = 12.00 for 12%
-- WHERE id = 'your-product-id';

