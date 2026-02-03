-- Complete Merchant Setup for Jewel Finance App
-- Run this in your Supabase SQL Editor

-- 1. Drop and recreate merchants table with all required columns
DROP TABLE IF EXISTS merchants CASCADE;

CREATE TABLE merchants (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id TEXT NOT NULL REFERENCES users(id),
    shop_name TEXT,
    business_type TEXT,
    business_address TEXT,
    gst_number TEXT,
    pan_number TEXT,
    bank_name TEXT,
    account_number TEXT,
    ifsc_code TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- 2. Ensure products table exists with proper schema
CREATE TABLE IF NOT EXISTS products (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    merchant_id TEXT NOT NULL,
    name TEXT NOT NULL,
    description TEXT,
    category TEXT NOT NULL,
    price DECIMAL(10,2) NOT NULL,
    stock INTEGER NOT NULL DEFAULT 0,
    stock_quantity INTEGER NOT NULL DEFAULT 0,
    image_url TEXT,
    weight DECIMAL(8,2),
    purity TEXT,
    is_active BOOLEAN DEFAULT true,
    sku TEXT,
    discount_perc DECIMAL(5,2) DEFAULT 0.0,
    tags TEXT,
    metal_type TEXT,
    gemstone TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- 3. Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_merchants_user_id ON merchants(user_id);
CREATE INDEX IF NOT EXISTS idx_products_merchant_id ON products(merchant_id);
CREATE INDEX IF NOT EXISTS idx_products_is_active ON products(is_active);
CREATE INDEX IF NOT EXISTS idx_products_category ON products(category);

-- 4. Create triggers for updated_at
CREATE OR REPLACE FUNCTION update_merchants_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

CREATE OR REPLACE FUNCTION update_products_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

CREATE TRIGGER update_merchants_updated_at 
    BEFORE UPDATE ON merchants
    FOR EACH ROW EXECUTE FUNCTION update_merchants_updated_at();

CREATE TRIGGER update_products_updated_at 
    BEFORE UPDATE ON products
    FOR EACH ROW EXECUTE FUNCTION update_products_updated_at();

-- 5. Grant permissions
GRANT ALL ON merchants TO authenticated;
GRANT ALL ON merchants TO anon;
GRANT ALL ON products TO authenticated;
GRANT ALL ON products TO anon;

-- 6. Enable RLS
ALTER TABLE merchants ENABLE ROW LEVEL SECURITY;
ALTER TABLE products ENABLE ROW LEVEL SECURITY;

-- 7. Create RLS policies for merchants
-- Merchants can read and update their own details
CREATE POLICY "Merchants can manage own details" ON merchants
    FOR ALL USING (user_id = auth.uid()::text);

-- Allow merchants to insert their own details
CREATE POLICY "Merchants can insert own details" ON merchants
    FOR INSERT WITH CHECK (user_id = auth.uid()::text);

-- 8. Create RLS policies for products
-- Merchants can manage their own products
CREATE POLICY "Merchants can manage own products" ON products
    FOR ALL USING (merchant_id = auth.uid()::text);

-- Allow merchants to insert their own products
CREATE POLICY "Merchants can insert own products" ON products
    FOR INSERT WITH CHECK (merchant_id = auth.uid()::text);

-- Allow anyone to read active products (for customer browsing)
CREATE POLICY "Anyone can read active products" ON products
    FOR SELECT USING (is_active = true);

-- 9. Test the table structures
SELECT 'merchants' as table_name, column_name, data_type, is_nullable 
FROM information_schema.columns 
WHERE table_name = 'merchants' 
ORDER BY ordinal_position

UNION ALL

SELECT 'products' as table_name, column_name, data_type, is_nullable 
FROM information_schema.columns 
WHERE table_name = 'products' 
ORDER BY ordinal_position;
