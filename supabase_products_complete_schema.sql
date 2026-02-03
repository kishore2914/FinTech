-- Complete Products Table Schema for Jewel Finance App
-- This matches the schema shown in the Supabase dashboard
-- Run this in your Supabase SQL Editor

-- Drop existing products table if it exists
DROP TABLE IF EXISTS products CASCADE;

-- Create products table with complete schema matching the dashboard
CREATE TABLE products (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    merchant_id UUID REFERENCES merchants(id),  -- Foreign key to merchants table
    name TEXT,
    description TEXT,
    price NUMERIC,
    category TEXT,
    image_url TEXT,
    weight TEXT,
    purity TEXT,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    sku TEXT,
    stock_quantity INTEGER DEFAULT 0,
    discount_perc NUMERIC DEFAULT 0,
    tags TEXT,
    metal_type TEXT,
    gemstone TEXT
);

-- Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_products_merchant_id ON products(merchant_id);
CREATE INDEX IF NOT EXISTS idx_products_is_active ON products(is_active);
CREATE INDEX IF NOT EXISTS idx_products_category ON products(category);
CREATE INDEX IF NOT EXISTS idx_products_sku ON products(sku);

-- Create trigger for updated_at
CREATE OR REPLACE FUNCTION update_products_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

CREATE TRIGGER update_products_updated_at 
    BEFORE UPDATE ON products
    FOR EACH ROW EXECUTE FUNCTION update_products_updated_at();

-- Grant permissions
GRANT ALL ON products TO authenticated;
GRANT ALL ON products TO anon;
GRANT ALL ON products TO service_role;

-- Test the table structure
SELECT column_name, data_type, is_nullable, column_default
FROM information_schema.columns 
WHERE table_name = 'products' 
ORDER BY ordinal_position;























