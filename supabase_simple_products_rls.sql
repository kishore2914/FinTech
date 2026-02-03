-- Simple RLS fix for products table
-- This allows all authenticated users to manage products

-- Enable RLS on products table
ALTER TABLE products ENABLE ROW LEVEL SECURITY;

-- Drop all existing policies
DROP POLICY IF EXISTS "Allow all authenticated users to manage products" ON products;
DROP POLICY IF EXISTS "Merchants can insert their own products" ON products;
DROP POLICY IF EXISTS "Merchants can view their own products" ON products;
DROP POLICY IF EXISTS "Merchants can update their own products" ON products;
DROP POLICY IF EXISTS "Merchants can delete their own products" ON products;
DROP POLICY IF EXISTS "Users can view all products" ON products;

-- Create a simple policy that allows all authenticated users to manage products
CREATE POLICY "Allow all authenticated users to manage products" ON products
    FOR ALL 
    USING (auth.role() = 'authenticated')
    WITH CHECK (auth.role() = 'authenticated');

-- Grant necessary permissions
GRANT ALL ON products TO authenticated;
GRANT USAGE ON SCHEMA public TO authenticated;

-- Verify the policy was created
SELECT schemaname, tablename, policyname, permissive, roles, cmd, qual, with_check
FROM pg_policies 
WHERE tablename = 'products';























