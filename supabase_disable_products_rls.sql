-- Temporarily disable RLS on products table for testing
-- WARNING: This removes security restrictions - use only for testing

-- Disable RLS on products table
ALTER TABLE products DISABLE ROW LEVEL SECURITY;

-- Grant all permissions to authenticated users
GRANT ALL ON products TO authenticated;
GRANT USAGE ON SCHEMA public TO authenticated;

-- Verify RLS is disabled
SELECT schemaname, tablename, rowsecurity 
FROM pg_tables 
WHERE tablename = 'products';























