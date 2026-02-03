-- Create User-Only Tables (if they don't exist)
-- Run this AFTER removing non-user tables
-- This ensures all user-related tables are properly created

-- ============================================
-- 1. users table (should already exist)
-- ============================================
CREATE TABLE IF NOT EXISTS users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email TEXT UNIQUE NOT NULL,
    full_name TEXT NOT NULL,
    phone TEXT,
    address TEXT,
    avatar_url TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================
-- 2. user_profiles table
-- ============================================
CREATE TABLE IF NOT EXISTS user_profiles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL,
    email TEXT,
    full_name TEXT,
    phone TEXT,
    address TEXT,
    avatar_url TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    CONSTRAINT user_profiles_user_id_fkey FOREIGN KEY (user_id) 
        REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_user_profiles_user_id 
    ON user_profiles(user_id);

-- ============================================
-- 3. wishlist table
-- ============================================
CREATE TABLE IF NOT EXISTS wishlist (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL,
    product_id UUID, -- Can be NULL if products table is removed
    product_name TEXT,
    product_price NUMERIC,
    product_image_url TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    CONSTRAINT wishlist_user_id_fkey FOREIGN KEY (user_id) 
        REFERENCES users(id) ON DELETE CASCADE,
    UNIQUE(user_id, product_id)
);

CREATE INDEX IF NOT EXISTS idx_wishlist_user_id 
    ON wishlist(user_id);

-- ============================================
-- 4. cart table (or user_cart)
-- ============================================
-- Check if cart exists, otherwise create user_cart
DO $$ 
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'cart') THEN
        CREATE TABLE IF NOT EXISTS user_cart (
            id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
            user_id UUID NOT NULL,
            product_id UUID, -- Can be NULL if products table is removed
            product_name TEXT,
            product_price NUMERIC,
            product_image_url TEXT,
            quantity INTEGER NOT NULL DEFAULT 1,
            created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
            updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
            CONSTRAINT user_cart_user_id_fkey FOREIGN KEY (user_id) 
                REFERENCES users(id) ON DELETE CASCADE,
            UNIQUE(user_id, product_id)
        );
        
        CREATE INDEX IF NOT EXISTS idx_user_cart_user_id 
            ON user_cart(user_id);
            
        RAISE NOTICE '✅ Created user_cart table';
    ELSE
        RAISE NOTICE '✅ cart table already exists';
    END IF;
END $$;

-- ============================================
-- 5. purchase_history table
-- ============================================
CREATE TABLE IF NOT EXISTS purchase_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL,
    order_id TEXT UNIQUE NOT NULL,
    product_name TEXT,
    product_price NUMERIC,
    product_image_url TEXT,
    quantity INTEGER NOT NULL DEFAULT 1,
    total_amount NUMERIC NOT NULL,
    payment_status TEXT DEFAULT 'pending' CHECK (payment_status IN ('pending', 'completed', 'failed', 'refunded')),
    order_status TEXT DEFAULT 'processing' CHECK (order_status IN ('processing', 'shipped', 'delivered', 'cancelled')),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    CONSTRAINT purchase_history_user_id_fkey FOREIGN KEY (user_id) 
        REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_purchase_history_user_id 
    ON purchase_history(user_id);
    
CREATE INDEX IF NOT EXISTS idx_purchase_history_order_id 
    ON purchase_history(order_id);

-- ============================================
-- 6. notifications table
-- ============================================
CREATE TABLE IF NOT EXISTS notifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL,
    title TEXT NOT NULL,
    message TEXT NOT NULL,
    type TEXT DEFAULT 'info' CHECK (type IN ('info', 'success', 'warning', 'error')),
    is_read BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    CONSTRAINT notifications_user_id_fkey FOREIGN KEY (user_id) 
        REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_notifications_user_id 
    ON notifications(user_id);
    
CREATE INDEX IF NOT EXISTS idx_notifications_is_read 
    ON notifications(is_read);

-- ============================================
-- Grant permissions
-- ============================================
GRANT ALL ON TABLE users TO authenticated;
GRANT ALL ON TABLE user_profiles TO authenticated;
GRANT ALL ON TABLE wishlist TO authenticated;
GRANT ALL ON TABLE purchase_history TO authenticated;
GRANT ALL ON TABLE notifications TO authenticated;

GRANT ALL ON TABLE users TO anon;
GRANT ALL ON TABLE user_profiles TO anon;
GRANT ALL ON TABLE wishlist TO anon;
GRANT ALL ON TABLE purchase_history TO anon;
GRANT ALL ON TABLE notifications TO anon;

-- Grant for cart or user_cart
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'cart') THEN
        GRANT ALL ON TABLE cart TO authenticated;
        GRANT ALL ON TABLE cart TO anon;
    END IF;
    
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'user_cart') THEN
        GRANT ALL ON TABLE user_cart TO authenticated;
        GRANT ALL ON TABLE user_cart TO anon;
    END IF;
END $$;

-- ============================================
-- Verification
-- ============================================
SELECT 
    '✅ USER TABLES CREATED' as status,
    table_name,
    CASE 
        WHEN table_name IN ('users', 'user_profiles', 'wishlist', 'cart', 'user_cart', 'purchase_history', 'notifications')
        THEN '✅ EXISTS'
        ELSE '⚠️ MISSING'
    END as status_check
FROM information_schema.tables 
WHERE table_schema = 'public' 
    AND table_type = 'BASE TABLE'
    AND table_name IN ('users', 'user_profiles', 'wishlist', 'cart', 'user_cart', 'purchase_history', 'notifications')
ORDER BY table_name;

SELECT 
    '🎉 SETUP COMPLETE!' as status,
    'All user-related tables are ready.' as message;
























