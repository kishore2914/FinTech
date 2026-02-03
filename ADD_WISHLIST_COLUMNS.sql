-- ============================================
-- Add Missing Columns to wishlist Table
-- ============================================
-- The wishlist table currently only has: id, user_id, product_id, created_at
-- This script adds the missing columns: product_name, product_price, product_image_url
-- Run this in Supabase SQL Editor

-- Add product_name column
ALTER TABLE wishlist 
ADD COLUMN IF NOT EXISTS product_name TEXT;

-- Add product_price column
ALTER TABLE wishlist 
ADD COLUMN IF NOT EXISTS product_price NUMERIC;

-- Add product_image_url column
ALTER TABLE wishlist 
ADD COLUMN IF NOT EXISTS product_image_url TEXT;

-- ============================================
-- Verification
-- ============================================
SELECT 
    '✅ WISHLIST TABLE COLUMNS' as status,
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns
WHERE table_schema = 'public' 
    AND table_name = 'wishlist'
ORDER BY ordinal_position;

-- Expected columns after migration:
-- 1. id (uuid)
-- 2. user_id (uuid)
-- 3. product_id (uuid)
-- 4. product_name (text) ← NEW
-- 5. product_price (numeric) ← NEW
-- 6. product_image_url (text) ← NEW
-- 7. created_at (timestamptz)

