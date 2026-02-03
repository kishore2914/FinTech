-- SQL script to match your actual merchants table schema
-- This shows the correct column names based on your Supabase table

-- Your actual merchants table has these columns:
-- id (uuid, primary key)
-- user_id (uuid, foreign key to users.id)
-- business_nam (text) - for shop name
-- business_type (text) - for business type
-- business_addr (text) - for business address
-- gst_number (text) - for GST number
-- business_pan (text) - for PAN number
-- bank_name (text) - for bank name
-- account_numl (text) - for account number
-- ifsc_code (text) - for IFSC code
-- is_verified (bool, default false)
-- created_at (timestamp, default now())
-- updated_at (timestamp, default now())
-- website_url (text)
-- commission_r (numeric, default 2.00)
-- total_referrals (int4, default 0)
-- total_commiss (numeric, default 0)
-- email (text)
-- name (text)
-- active (bool, default true)

-- The table already exists with the correct structure
-- No need to recreate it

-- Just ensure RLS policies are set up correctly:
ALTER TABLE merchants ENABLE ROW LEVEL SECURITY;

-- Drop existing policies if they exist
DROP POLICY IF EXISTS "Merchants can manage own details" ON merchants;
DROP POLICY IF EXISTS "Merchants can insert own details" ON merchants;

-- Create RLS policies
CREATE POLICY "Merchants can manage own details" ON merchants
    FOR ALL USING (user_id = auth.uid());

CREATE POLICY "Merchants can insert own details" ON merchants
    FOR INSERT WITH CHECK (user_id = auth.uid());

-- Grant permissions
GRANT ALL ON merchants TO authenticated;
GRANT ALL ON merchants TO anon;

-- Test the table structure
SELECT column_name, data_type, is_nullable 
FROM information_schema.columns 
WHERE table_name = 'merchants' 
ORDER BY ordinal_position;

