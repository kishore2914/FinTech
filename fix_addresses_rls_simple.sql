-- Simple Fix for addresses table RLS
-- Run this in your Supabase SQL Editor to allow address operations

-- Option 1: Disable RLS completely (simplest - recommended for local auth)
ALTER TABLE addresses DISABLE ROW LEVEL SECURITY;

-- Option 2: If you want to keep RLS enabled, drop old policies and create permissive ones
-- Uncomment below if you prefer Option 2 over Option 1

/*
-- Drop all existing policies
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





















