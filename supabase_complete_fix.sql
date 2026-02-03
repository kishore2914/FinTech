-- Complete Fix for Products Table
-- Run this in your Supabase SQL Editor

-- First, check if products table exists and create if it doesn't
CREATE TABLE IF NOT EXISTS products (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    merchant_id TEXT,
    name TEXT NOT NULL,
    description TEXT,
    category TEXT NOT NULL,
    price DECIMAL(10,2) NOT NULL,
    stock INTEGER NOT NULL DEFAULT 0,
    image_url TEXT,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Add foreign key constraint if it doesn't exist
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'products_merchant_id_fkey'
    ) THEN
        ALTER TABLE products 
        ADD CONSTRAINT products_merchant_id_fkey 
        FOREIGN KEY (merchant_id) REFERENCES users(id);
    END IF;
END $$;

-- Ensure all required columns exist with correct types
ALTER TABLE products 
ALTER COLUMN stock SET DEFAULT 0,
ALTER COLUMN is_active SET DEFAULT true;

-- Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_products_merchant_id ON products(merchant_id);
CREATE INDEX IF NOT EXISTS idx_products_is_active ON products(is_active);
CREATE INDEX IF NOT EXISTS idx_products_category ON products(category);

-- Create trigger for updated_at
CREATE OR REPLACE FUNCTION update_products_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

DROP TRIGGER IF EXISTS update_products_updated_at ON products;
CREATE TRIGGER update_products_updated_at 
    BEFORE UPDATE ON products
    FOR EACH ROW EXECUTE FUNCTION update_products_updated_at();

-- Grant permissions
GRANT ALL ON products TO authenticated;
GRANT ALL ON products TO anon;

-- Test with a sample insert
INSERT INTO products (merchant_id, name, description, category, price, stock, is_active)
VALUES ('test_merchant', 'Test Product', 'Test Description', 'Test Category', 100.00, 10, true)
ON CONFLICT (id) DO NOTHING;

-- Verify the table structure
SELECT column_name, data_type, is_nullable, column_default
FROM information_schema.columns 
WHERE table_name = 'products' 
ORDER BY ordinal_position;

-- Clean up test data
DELETE FROM products WHERE name = 'Test Product';





























