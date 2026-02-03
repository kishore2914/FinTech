-- Fix RLS (Row Level Security) policies for metal_pricing table
-- This allows the app to read metal pricing data
-- Run this in your Supabase SQL Editor

-- Step 1: Enable RLS on metal_pricing table (if not already enabled)
ALTER TABLE metal_pricing ENABLE ROW LEVEL SECURITY;

-- Step 2: Drop existing policies if they exist (to avoid conflicts)
DROP POLICY IF EXISTS "Allow public read metal_pricing" ON metal_pricing;
DROP POLICY IF EXISTS "Allow authenticated read metal_pricing" ON metal_pricing;
DROP POLICY IF EXISTS "Allow anon read metal_pricing" ON metal_pricing;

-- Step 3: Create policy to allow public read access (since metal pricing is public data)
CREATE POLICY "Allow public read metal_pricing"
ON metal_pricing
FOR SELECT
TO public
USING (true);

-- Step 4: Also allow authenticated users to read
CREATE POLICY "Allow authenticated read metal_pricing"
ON metal_pricing
FOR SELECT
TO authenticated
USING (true);

-- Step 5: Also allow anon users to read (for unauthenticated app access)
CREATE POLICY "Allow anon read metal_pricing"
ON metal_pricing
FOR SELECT
TO anon
USING (true);

-- Step 6: Verify the policies
SELECT 
    schemaname,
    tablename,
    policyname,
    permissive,
    roles,
    cmd,
    qual,
    with_check
FROM pg_policies
WHERE tablename = 'metal_pricing';

-- Step 7: Test the query (should return data)
SELECT COUNT(*) as total_records FROM metal_pricing;
SELECT metal_type, purity, price_per_gram FROM metal_pricing LIMIT 5;

