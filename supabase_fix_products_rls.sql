-- Fix Row Level Security policies for products table
-- This script allows merchants to insert, update, and select their own products

-- First, let's check if RLS is enabled on the products table
-- If not, we'll enable it
ALTER TABLE products ENABLE ROW LEVEL SECURITY;

-- Drop existing policies if they exist (to avoid conflicts)
DROP POLICY IF EXISTS "Merchants can insert their own products" ON products;
DROP POLICY IF EXISTS "Merchants can view their own products" ON products;
DROP POLICY IF EXISTS "Merchants can update their own products" ON products;
DROP POLICY IF EXISTS "Merchants can delete their own products" ON products;
DROP POLICY IF EXISTS "Users can view all products" ON products;

-- Create RLS policies for products table

-- Policy 1: Allow merchants to insert their own products
CREATE POLICY "Merchants can insert their own products" ON products
    FOR INSERT 
    WITH CHECK (merchant_id = auth.uid());

-- Policy 2: Allow merchants to view their own products
CREATE POLICY "Merchants can view their own products" ON products
    FOR SELECT 
    USING (merchant_id = auth.uid());

-- Policy 3: Allow merchants to update their own products
CREATE POLICY "Merchants can update their own products" ON products
    FOR UPDATE 
    USING (merchant_id = auth.uid())
    WITH CHECK (merchant_id = auth.uid());

-- Policy 4: Allow merchants to delete their own products
CREATE POLICY "Merchants can delete their own products" ON products
    FOR DELETE 
    USING (merchant_id = auth.uid());

-- Policy 5: Allow all authenticated users to view all products (for user home screen)
CREATE POLICY "Users can view all products" ON products
    FOR SELECT 
    USING (auth.role() = 'authenticated');

-- Grant necessary permissions to authenticated users
GRANT ALL ON products TO authenticated;
GRANT USAGE ON SCHEMA public TO authenticated;

-- Optional: Create a function to check if user is a merchant
CREATE OR REPLACE FUNCTION is_merchant(user_id UUID)
RETURNS BOOLEAN AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1 FROM merchants 
        WHERE user_id = user_id
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Optional: Create a more restrictive policy that checks if user is a merchant
-- Uncomment the following if you want to restrict product creation to verified merchants only
/*
DROP POLICY IF EXISTS "Only merchants can insert products" ON products;
CREATE POLICY "Only merchants can insert products" ON products
    FOR INSERT 
    WITH CHECK (
        merchant_id = auth.uid() 
        AND is_merchant(auth.uid())
    );
*/

-- Verify the policies were created
SELECT schemaname, tablename, policyname, permissive, roles, cmd, qual, with_check
FROM pg_policies 
WHERE tablename = 'products';























