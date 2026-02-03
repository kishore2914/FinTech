-- DIAGNOSTIC SCRIPT: Check your merchants table structure
-- Run this in your Supabase SQL Editor to see what columns actually exist

-- 1. Check all columns in merchants table
SELECT 
    column_name, 
    data_type, 
    is_nullable,
    column_default
FROM information_schema.columns 
WHERE table_name = 'merchants' 
ORDER BY ordinal_position;

-- 2. Check if the table exists and has any data
SELECT COUNT(*) as total_records FROM merchants;

-- 3. Check the first few records (if any exist)
SELECT * FROM merchants LIMIT 3;

-- 4. Test inserting with minimal data to see what works
-- This will help identify which columns actually exist
INSERT INTO merchants (user_id) 
VALUES ('test-diagnostic-user-id')
ON CONFLICT (user_id) DO NOTHING;

-- 5. Check if the test record was inserted
SELECT * FROM merchants WHERE user_id = 'test-diagnostic-user-id';

-- 6. Clean up test record
DELETE FROM merchants WHERE user_id = 'test-diagnostic-user-id';

