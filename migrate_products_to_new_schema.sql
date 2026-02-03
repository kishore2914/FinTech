-- Migration Script: Update Products Table to New Schema
-- This script migrates the products table to the new schema with user_profiles reference
-- Run this in your Supabase SQL Editor

-- Step 1: Check if user_profiles table exists, if not create it (or you may need to create it separately)
-- Note: If user_profiles doesn't exist, you'll need to create it first or adjust the foreign key

-- Step 2: Backup existing data (optional but recommended)
CREATE TABLE IF NOT EXISTS products_backup AS SELECT * FROM products;

-- Step 3: Drop existing foreign key constraints
DO $$ 
BEGIN
    -- Drop foreign key constraint if it exists
    IF EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'products_merchant_id_fkey'
    ) THEN
        ALTER TABLE products DROP CONSTRAINT products_merchant_id_fkey;
    END IF;
END $$;

-- Step 4: Drop existing indexes that will be recreated
DROP INDEX IF EXISTS idx_products_merchant_id;
DROP INDEX IF EXISTS idx_products_created_at;
DROP INDEX IF EXISTS idx_products_is_active;
DROP INDEX IF EXISTS idx_products_category;
DROP INDEX IF EXISTS idx_products_sku;

-- Step 5: Drop the old products table
DROP TABLE IF EXISTS products CASCADE;

-- Step 6: Create new products table with the new schema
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

-- Step 7: Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_products_merchant_id 
    ON public.products USING btree (merchant_id) 
    TABLESPACE pg_default;

CREATE INDEX IF NOT EXISTS idx_products_created_at 
    ON public.products USING btree (created_at DESC) 
    TABLESPACE pg_default;

CREATE INDEX IF NOT EXISTS idx_products_is_active 
    ON public.products USING btree (is_active) 
    TABLESPACE pg_default;

CREATE INDEX IF NOT EXISTS idx_products_category 
    ON public.products USING btree (category) 
    TABLESPACE pg_default;

CREATE INDEX IF NOT EXISTS idx_products_sku 
    ON public.products USING btree (sku) 
    TABLESPACE pg_default;

-- Step 8: Grant permissions
GRANT ALL ON TABLE public.products TO authenticated;
GRANT ALL ON TABLE public.products TO anon;
GRANT ALL ON TABLE public.products TO service_role;

-- Step 9: Migrate data from backup if needed (adjust based on your needs)
-- Note: This assumes merchant_id needs to be converted from TEXT to UUID
-- You may need to adjust this based on your user_profiles table structure
/*
INSERT INTO public.products (
    id, merchant_id, name, description, price, image_url, created_at, 
    category, is_active
)
SELECT 
    id,
    -- Convert merchant_id from TEXT to UUID (adjust this based on your user_profiles structure)
    (SELECT id FROM public.user_profiles WHERE id::text = products_backup.merchant_id LIMIT 1)::uuid,
    name,
    description,
    price,
    image_url,
    created_at,
    category,
    COALESCE(is_active, true)
FROM products_backup
WHERE EXISTS (
    SELECT 1 FROM public.user_profiles 
    WHERE id::text = products_backup.merchant_id
);
*/

-- Step 10: Verify the new table structure
SELECT 
    column_name, 
    data_type, 
    is_nullable, 
    column_default
FROM information_schema.columns 
WHERE table_schema = 'public' 
    AND table_name = 'products' 
ORDER BY ordinal_position;

-- Step 11: Show table info
SELECT 
    'Products table migrated successfully!' as status,
    COUNT(*) as total_rows
FROM public.products;
























