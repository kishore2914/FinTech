-- Fix Cart Table - Ensure cart table exists and works with user_profiles
-- Run this in Supabase SQL Editor

-- Step 1: Drop existing cart/user_cart tables if they have wrong structure
DROP TABLE IF EXISTS user_cart CASCADE;
DROP TABLE IF EXISTS cart CASCADE;

-- Step 2: Create cart table with correct structure
-- Using TEXT for user_id to match user_profiles table structure
CREATE TABLE IF NOT EXISTS cart (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id TEXT NOT NULL,
    product_id UUID NOT NULL,
    quantity INTEGER NOT NULL DEFAULT 1,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    CONSTRAINT cart_product_id_fkey FOREIGN KEY (product_id) 
        REFERENCES public.products(id) ON DELETE CASCADE,
    UNIQUE(user_id, product_id)
);

-- Step 3: Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_cart_user_id ON cart(user_id);
CREATE INDEX IF NOT EXISTS idx_cart_product_id ON cart(product_id);
CREATE INDEX IF NOT EXISTS idx_cart_created_at ON cart(created_at);

-- Step 4: Create or ensure update_updated_at_column function exists
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $func$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$func$ LANGUAGE plpgsql;

-- Step 4b: Create trigger for updated_at
DROP TRIGGER IF EXISTS update_cart_updated_at ON cart;
CREATE TRIGGER update_cart_updated_at 
    BEFORE UPDATE ON cart 
    FOR EACH ROW 
    EXECUTE FUNCTION update_updated_at_column();

-- Step 5: Grant permissions
GRANT ALL ON cart TO authenticated;
GRANT ALL ON cart TO anon;
GRANT ALL ON cart TO service_role;

-- Step 6: Disable RLS on cart (since we're using local auth)
ALTER TABLE cart DISABLE ROW LEVEL SECURITY;

-- Step 7: Verify the table was created
SELECT 
    '✅ Cart table created successfully' as status,
    COUNT(*) as column_count
FROM information_schema.columns 
WHERE table_schema = 'public' 
    AND table_name = 'cart';

-- Step 8: Show table structure
SELECT 
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns
WHERE table_schema = 'public'
    AND table_name = 'cart'
ORDER BY ordinal_position;

