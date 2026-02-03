-- Cleanup Duplicate Metal Pricing Records
-- This script removes duplicate records and keeps only the most recent one for each metal_type + purity combination
-- Run this in your Supabase SQL Editor

-- Step 1: Check current duplicates
SELECT 
    metal_type, 
    purity, 
    COUNT(*) as duplicate_count,
    MIN(created_at) as oldest_record,
    MAX(updated_at) as newest_record
FROM metal_pricing
GROUP BY metal_type, purity
HAVING COUNT(*) > 1
ORDER BY duplicate_count DESC;

-- Step 2: Create a temporary table with only the most recent record for each metal_type + purity
CREATE TEMP TABLE metal_pricing_clean AS
SELECT DISTINCT ON (metal_type, purity)
    id,
    metal_type,
    purity,
    price_per_gram,
    updated_at,
    created_at
FROM metal_pricing
ORDER BY metal_type, purity, updated_at DESC, created_at DESC;

-- Step 3: Delete all records from metal_pricing
TRUNCATE TABLE metal_pricing;

-- Step 4: Insert cleaned records back
INSERT INTO metal_pricing (id, metal_type, purity, price_per_gram, updated_at, created_at)
SELECT 
    id,
    metal_type,
    purity,
    price_per_gram,
    updated_at,
    created_at
FROM metal_pricing_clean;

-- Step 5: Add unique constraint if it doesn't exist (to prevent future duplicates)
-- First, drop the constraint if it exists
ALTER TABLE metal_pricing 
DROP CONSTRAINT IF EXISTS unique_metal_purity;

-- Add the unique constraint
ALTER TABLE metal_pricing 
ADD CONSTRAINT unique_metal_purity UNIQUE (metal_type, purity);

-- Step 6: Verify cleanup
SELECT 
    metal_type, 
    purity, 
    COUNT(*) as record_count,
    price_per_gram,
    updated_at
FROM metal_pricing
GROUP BY metal_type, purity, price_per_gram, updated_at
ORDER BY metal_type, purity;

-- Step 7: Show summary
SELECT 
    'Total records after cleanup: ' || COUNT(*)::text as summary
FROM metal_pricing;

