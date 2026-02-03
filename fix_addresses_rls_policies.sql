-- Fix RLS Policies for addresses table to work with local authentication
-- Run this in your Supabase SQL Editor

-- SOLUTION 1: Disable RLS completely (RECOMMENDED for local auth)
ALTER TABLE addresses DISABLE ROW LEVEL SECURITY;

-- SOLUTION 2: If you want to keep RLS enabled, use permissive policies
-- Uncomment the section below if you prefer Solution 2

/*
-- Drop existing policies that use auth.uid()
DROP POLICY IF EXISTS "Users can manage their own addresses" ON addresses;
DROP POLICY IF EXISTS "Users can view their own addresses" ON addresses;
DROP POLICY IF EXISTS "Users can insert their own addresses" ON addresses;
DROP POLICY IF EXISTS "Users can delete their own addresses" ON addresses;
DROP POLICY IF EXISTS "Users can update their own addresses" ON addresses;

-- Create permissive policies that allow all operations
CREATE POLICY "Allow all operations on addresses" ON addresses
    FOR ALL
    USING (true)
    WITH CHECK (true);
*/

-- Alternative: More restrictive policies (uncomment if you want to use these instead)
-- These require you to pass user_id in a JWT claim or use a different auth method
/*
CREATE POLICY "Users can view their own addresses" ON addresses
    FOR SELECT
    USING (user_id::text = current_setting('request.jwt.claims', true)::json->>'user_id');

CREATE POLICY "Users can insert their own addresses" ON addresses
    FOR INSERT
    WITH CHECK (user_id::text = current_setting('request.jwt.claims', true)::json->>'user_id');
*/

-- If the above policies are too permissive, you can temporarily disable RLS:
-- ALTER TABLE addresses DISABLE ROW LEVEL SECURITY;

-- Then re-enable it later with proper policies:
-- ALTER TABLE addresses ENABLE ROW LEVEL SECURITY;

