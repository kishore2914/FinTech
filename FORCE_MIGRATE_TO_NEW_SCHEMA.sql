-- FORCE MIGRATION: Remove Old Schema and Create New Schema
-- This script FORCEFULLY removes the old products table and creates the new one
-- Run this in your Supabase SQL Editor
-- WARNING: This will DELETE all existing products data!

-- Step 1: Drop ALL old products tables and related objects
DROP TABLE IF EXISTS public.products CASCADE;
DROP TABLE IF EXISTS products CASCADE;
DROP TABLE IF EXISTS products_backup CASCADE;
DROP TABLE IF EXISTS products_backup_migration CASCADE;

-- Step 2: Drop any views or functions that reference products
DROP VIEW IF EXISTS products_view CASCADE;
DROP FUNCTION IF EXISTS update_products_updated_at() CASCADE;

-- Step 3: Verify user_profiles table exists (REQUIRED for foreign key)
DO $$ 
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'user_profiles') THEN
        RAISE EXCEPTION 'user_profiles table does not exist! Please create it first using create_user_profiles_table.sql';
    END IF;
END $$;

-- Step 4: Create the NEW products table with the exact schema you specified
CREATE TABLE public.products (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    merchant_id UUID NOT NULL,
    name TEXT NOT NULL,
    description TEXT NULL,
    price NUMERIC NULL,
    image_path TEXT NULL,
    image_url TEXT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    category TEXT NULL,
    purity TEXT NULL,
    weight NUMERIC NULL,
    metal_type TEXT NULL,
    gemstone TEXT NULL,
    discount_percent NUMERIC NULL,
    stock_qty INTEGER NULL,
    is_active BOOLEAN NULL DEFAULT TRUE,
    color TEXT NULL,
    dimensions TEXT NULL,
    warranty TEXT NULL,
    sku TEXT NULL,
    tags TEXT NULL,
    shipping_charge NUMERIC NULL,
    CONSTRAINT products_pkey PRIMARY KEY (id),
    CONSTRAINT products_merchant_id_fkey FOREIGN KEY (merchant_id) 
        REFERENCES public.user_profiles (id) ON DELETE CASCADE
) TABLESPACE pg_default;

-- Step 5: Create indexes exactly as specified
CREATE INDEX IF NOT EXISTS idx_products_merchant_id 
    ON public.products USING btree (merchant_id) 
    TABLESPACE pg_default;

CREATE INDEX IF NOT EXISTS idx_products_created_at 
    ON public.products USING btree (created_at DESC) 
    TABLESPACE pg_default;

-- Additional useful indexes
CREATE INDEX IF NOT EXISTS idx_products_is_active 
    ON public.products USING btree (is_active) 
    TABLESPACE pg_default;

CREATE INDEX IF NOT EXISTS idx_products_category 
    ON public.products USING btree (category) 
    TABLESPACE pg_default;

CREATE INDEX IF NOT EXISTS idx_products_sku 
    ON public.products USING btree (sku) 
    TABLESPACE pg_default;

-- Step 6: Grant permissions
GRANT ALL ON TABLE public.products TO authenticated;
GRANT ALL ON TABLE public.products TO anon;
GRANT ALL ON TABLE public.products TO service_role;

-- Step 7: Verify the new schema is correct
SELECT 
    '✅ NEW SCHEMA VERIFICATION' as status,
    column_name, 
    data_type, 
    is_nullable
FROM information_schema.columns 
WHERE table_schema = 'public' 
    AND table_name = 'products' 
ORDER BY ordinal_position;

-- Step 8: Verify foreign key constraint
SELECT 
    '✅ FOREIGN KEY VERIFICATION' as status,
    tc.constraint_name,
    tc.table_name,
    kcu.column_name,
    ccu.table_name AS foreign_table_name,
    ccu.column_name AS foreign_column_name
FROM information_schema.table_constraints AS tc
JOIN information_schema.key_column_usage AS kcu
    ON tc.constraint_name = kcu.constraint_name
JOIN information_schema.constraint_column_usage AS ccu
    ON ccu.constraint_name = tc.constraint_name
WHERE tc.constraint_type = 'FOREIGN KEY'
    AND tc.table_name = 'products';

-- Step 9: Show table row count (should be 0 for new table)
SELECT 
    '✅ TABLE STATUS' as status,
    COUNT(*) as total_rows,
    COUNT(*) FILTER (WHERE is_active = true) as active_rows
FROM public.products;

-- Step 10: IMPORTANT - Check merchant_id type
SELECT 
    '✅ SCHEMA CHECK' as status,
    column_name,
    data_type,
    CASE 
        WHEN column_name = 'merchant_id' AND data_type = 'uuid' THEN '✅ CORRECT - merchant_id is UUID'
        WHEN column_name = 'merchant_id' AND data_type != 'uuid' THEN '❌ WRONG - merchant_id should be UUID'
        ELSE 'OK'
    END as validation
FROM information_schema.columns 
WHERE table_schema = 'public' 
    AND table_name = 'products'
    AND column_name = 'merchant_id';

SELECT '✅ Migration complete! New schema is active.' as final_status;
























