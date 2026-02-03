-- Complete Products Table Migration
-- This script creates the new products table with all required fields
-- Run this AFTER creating user_profiles table
-- Run this in your Supabase SQL Editor

-- IMPORTANT: Make sure user_profiles table exists before running this script
-- If user_profiles doesn't exist, run create_user_profiles_table.sql first

-- Step 1: Backup existing products (if any)
DO $$ 
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'products') THEN
        CREATE TABLE IF NOT EXISTS products_backup_migration AS 
        SELECT * FROM products;
        RAISE NOTICE 'Products table backed up to products_backup_migration';
    END IF;
END $$;

-- Step 2: Drop existing products table and constraints
DROP TABLE IF EXISTS public.products CASCADE;

-- Step 3: Create the new products table with complete schema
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

-- Step 4: Create indexes for performance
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

-- Step 5: Grant permissions
GRANT ALL ON TABLE public.products TO authenticated;
GRANT ALL ON TABLE public.products TO anon;
GRANT ALL ON TABLE public.products TO service_role;

-- Step 6: Verify table structure
SELECT 
    column_name, 
    data_type, 
    is_nullable, 
    column_default
FROM information_schema.columns 
WHERE table_schema = 'public' 
    AND table_name = 'products' 
ORDER BY ordinal_position;

-- Step 7: Show success message
SELECT '✅ Products table created successfully with new schema!' as status;
























