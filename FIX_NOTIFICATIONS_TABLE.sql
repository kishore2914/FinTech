-- Fix Notifications Table - Ensure user_id accepts TEXT
-- Run this in Supabase SQL Editor

-- Step 1: Check if notifications table exists and modify user_id column
DO $$
BEGIN
    -- If notifications table exists with UUID user_id, alter it to TEXT
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'notifications') THEN
        -- Drop foreign key constraint if it exists
        ALTER TABLE notifications DROP CONSTRAINT IF EXISTS notifications_user_id_fkey;
        
        -- Change user_id column to TEXT
        ALTER TABLE notifications ALTER COLUMN user_id TYPE TEXT USING user_id::TEXT;
        
        RAISE NOTICE '✅ Updated notifications.user_id to TEXT';
    ELSE
        -- Create notifications table with TEXT user_id
        CREATE TABLE notifications (
            id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
            user_id TEXT NOT NULL,
            title TEXT NOT NULL,
            message TEXT NOT NULL,
            type TEXT DEFAULT 'info' CHECK (type IN ('info', 'success', 'warning', 'error')),
            is_read BOOLEAN DEFAULT FALSE,
            created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
        );
        
        RAISE NOTICE '✅ Created notifications table with TEXT user_id';
    END IF;
END $$;

-- Step 2: Create indexes
CREATE INDEX IF NOT EXISTS idx_notifications_user_id ON notifications(user_id);
CREATE INDEX IF NOT EXISTS idx_notifications_is_read ON notifications(is_read);
CREATE INDEX IF NOT EXISTS idx_notifications_created_at ON notifications(created_at);

-- Step 3: Grant permissions
GRANT ALL ON notifications TO authenticated;
GRANT ALL ON notifications TO anon;
GRANT ALL ON notifications TO service_role;

-- Step 4: Disable RLS (since using local auth)
ALTER TABLE notifications DISABLE ROW LEVEL SECURITY;

-- Step 5: Verify table structure
SELECT 
    'Notifications Table Structure' as info,
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns
WHERE table_schema = 'public'
    AND table_name = 'notifications'
ORDER BY ordinal_position;























