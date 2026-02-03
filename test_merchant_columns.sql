-- Test script to check what columns exist in your merchants table
-- Run this in your Supabase SQL Editor

-- Check what columns actually exist in the merchants table
SELECT column_name, data_type, is_nullable 
FROM information_schema.columns 
WHERE table_name = 'merchants' 
ORDER BY ordinal_position;

-- Try to insert a test record to see what columns are missing
-- This will show exactly which columns don't exist
INSERT INTO merchants (
    user_id,
    business_nam,
    business_type,
    business_addr,
    gst_number,
    business_pan
) VALUES (
    'test-user-id',
    'Test Shop',
    'Test Type',
    'Test Address',
    'TEST123',
    'TESTPAN123'
);

-- If the above works, delete the test record
DELETE FROM merchants WHERE user_id = 'test-user-id';

