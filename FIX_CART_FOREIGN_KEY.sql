-- Fix Cart Table Foreign Key to Products
-- Run this in Supabase SQL Editor after running the products migration
-- This fixes the error: "Could not find a relationship between 'cart' and 'products'"

-- Fix cart table (if it exists)
DO $$ 
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'cart') THEN
        -- Drop old foreign key constraints if they exist
        ALTER TABLE cart DROP CONSTRAINT IF EXISTS cart_product_id_fkey;
        ALTER TABLE cart DROP CONSTRAINT IF EXISTS fk_cart_product;
        ALTER TABLE cart DROP CONSTRAINT IF EXISTS cart_products_id_fkey;
        
        -- Recreate foreign key to new products table
        ALTER TABLE cart 
            ADD CONSTRAINT cart_product_id_fkey 
            FOREIGN KEY (product_id) 
            REFERENCES public.products(id) 
            ON DELETE CASCADE;
            
        RAISE NOTICE '✅ Fixed cart table foreign key to products';
    ELSE
        RAISE NOTICE '⚠️ cart table does not exist';
    END IF;
END $$;

-- Fix user_cart table (if it exists)
DO $$ 
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'user_cart') THEN
        -- Drop old foreign key constraints if they exist
        ALTER TABLE user_cart DROP CONSTRAINT IF EXISTS user_cart_product_id_fkey;
        ALTER TABLE user_cart DROP CONSTRAINT IF EXISTS fk_user_cart_product;
        ALTER TABLE user_cart DROP CONSTRAINT IF EXISTS user_cart_products_id_fkey;
        
        -- Recreate foreign key to new products table
        ALTER TABLE user_cart 
            ADD CONSTRAINT user_cart_product_id_fkey 
            FOREIGN KEY (product_id) 
            REFERENCES public.products(id) 
            ON DELETE CASCADE;
            
        RAISE NOTICE '✅ Fixed user_cart table foreign key to products';
    ELSE
        RAISE NOTICE '⚠️ user_cart table does not exist';
    END IF;
END $$;

-- Verify the foreign key was created
SELECT 
    '✅ VERIFICATION: Cart Foreign Key' as check_type,
    tc.table_name,
    tc.constraint_name,
    kcu.column_name,
    ccu.table_name AS foreign_table_name,
    ccu.column_name AS foreign_column_name
FROM information_schema.table_constraints AS tc
JOIN information_schema.key_column_usage AS kcu
    ON tc.constraint_name = kcu.constraint_name
JOIN information_schema.constraint_column_usage AS ccu
    ON ccu.constraint_name = tc.constraint_name
WHERE tc.constraint_type = 'FOREIGN KEY'
    AND ccu.table_name = 'products'
    AND (tc.table_name = 'cart' OR tc.table_name = 'user_cart');

-- Final status
SELECT 
    '✅ Cart foreign key fix complete!' as status,
    'Cart table should now be able to join with products table.' as message;
























