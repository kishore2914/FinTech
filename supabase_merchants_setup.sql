-- Create merchants table for storing merchant business details
-- Run this in your Supabase SQL Editor

-- Create merchants table
CREATE TABLE IF NOT EXISTS merchants (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id TEXT NOT NULL REFERENCES users(id),
    shop_name TEXT,
    business_type TEXT,
    business_address TEXT,
    gst_number TEXT,
    pan_number TEXT,
    bank_name TEXT,
    account_number TEXT,
    ifsc_code TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_merchants_user_id ON merchants(user_id);

-- Create trigger for updated_at
CREATE OR REPLACE FUNCTION update_merchants_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

CREATE TRIGGER update_merchants_updated_at 
    BEFORE UPDATE ON merchants
    FOR EACH ROW EXECUTE FUNCTION update_merchants_updated_at();

-- Grant permissions
GRANT ALL ON merchants TO authenticated;
GRANT ALL ON merchants TO anon;

-- Enable RLS
ALTER TABLE merchants ENABLE ROW LEVEL SECURITY;

-- Create RLS policies
-- Merchants can read and update their own details
CREATE POLICY "Merchants can manage own details" ON merchants
    FOR ALL USING (user_id = auth.uid()::text);

-- Allow merchants to insert their own details
CREATE POLICY "Merchants can insert own details" ON merchants
    FOR INSERT WITH CHECK (user_id = auth.uid()::text);

-- Test the table structure
SELECT column_name, data_type, is_nullable 
FROM information_schema.columns 
WHERE table_name = 'merchants' 
ORDER BY ordinal_position;

