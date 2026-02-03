-- Create user_cart table for Jewel Finance App
-- Run this in your Supabase SQL Editor

-- 1. Create user_cart table
CREATE TABLE IF NOT EXISTS user_cart (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    product_id UUID NOT NULL REFERENCES products(id) ON DELETE CASCADE,
    quantity INTEGER NOT NULL DEFAULT 1,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(user_id, product_id) -- Prevent duplicate items for same user
);

-- 2. Create indexes for better performance
CREATE INDEX IF NOT EXISTS idx_user_cart_user_id ON user_cart(user_id);
CREATE INDEX IF NOT EXISTS idx_user_cart_product_id ON user_cart(product_id);
CREATE INDEX IF NOT EXISTS idx_user_cart_created_at ON user_cart(created_at);

-- 3. Create trigger for updated_at
CREATE TRIGGER update_user_cart_updated_at 
    BEFORE UPDATE ON user_cart 
    FOR EACH ROW 
    EXECUTE FUNCTION update_updated_at_column();

-- 4. Grant permissions
GRANT ALL ON user_cart TO authenticated;

-- 5. Test the table creation
SELECT 'user_cart table created successfully' as status;
