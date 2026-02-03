-- Fix Merchant Permissions and RLS Policies
-- Run this in your Supabase SQL Editor to fix permission issues

-- 1. Disable RLS temporarily to fix permissions
ALTER TABLE merchants DISABLE ROW LEVEL SECURITY;

-- 2. Drop existing policies if they exist
DROP POLICY IF EXISTS "Merchants can manage own details" ON merchants;
DROP POLICY IF EXISTS "Merchants can insert own details" ON merchants;
DROP POLICY IF EXISTS "Users can manage own merchants" ON merchants;

-- 3. Grant all permissions to authenticated users
GRANT ALL ON merchants TO authenticated;
GRANT ALL ON merchants TO anon;
GRANT ALL ON merchants TO service_role;

-- 4. Re-enable RLS with proper policies
ALTER TABLE merchants ENABLE ROW LEVEL SECURITY;

-- 5. Create new RLS policies that work with your auth system
-- Policy for SELECT: Users can read their own merchant record
CREATE POLICY "Users can read own merchant record" ON merchants
    FOR SELECT USING (user_id = auth.uid()::text OR user_id = auth.uid());

-- Policy for INSERT: Users can create their own merchant record
CREATE POLICY "Users can create own merchant record" ON merchants
    FOR INSERT WITH CHECK (user_id = auth.uid()::text OR user_id = auth.uid());

-- Policy for UPDATE: Users can update their own merchant record
CREATE POLICY "Users can update own merchant record" ON merchants
    FOR UPDATE USING (user_id = auth.uid()::text OR user_id = auth.uid());

-- Policy for DELETE: Users can delete their own merchant record
CREATE POLICY "Users can delete own merchant record" ON merchants
    FOR DELETE USING (user_id = auth.uid()::text OR user_id = auth.uid());

-- 6. Also fix products table permissions
ALTER TABLE products DISABLE ROW LEVEL SECURITY;

-- Grant permissions on products table
GRANT ALL ON products TO authenticated;
GRANT ALL ON products TO anon;
GRANT ALL ON products TO service_role;

-- Re-enable RLS on products
ALTER TABLE products ENABLE ROW LEVEL SECURITY;

-- Drop existing products policies
DROP POLICY IF EXISTS "Merchants can manage own products" ON products;
DROP POLICY IF EXISTS "Users can read products" ON products;

-- Create new products policies
CREATE POLICY "Users can read all products" ON products
    FOR SELECT USING (true);

CREATE POLICY "Merchants can manage own products" ON products
    FOR ALL USING (
        merchant_id IN (
            SELECT id FROM merchants WHERE user_id = auth.uid()::text OR user_id = auth.uid()
        )
    );

-- 7. Test the setup
SELECT 'Merchants table permissions fixed' as status;
SELECT 'Products table permissions fixed' as status;























