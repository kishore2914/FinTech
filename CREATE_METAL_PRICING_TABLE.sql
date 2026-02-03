-- Create Metal Pricing Table for Jewel Finance App
-- This table stores current gold and silver rates by karat/purity
-- Run this in your Supabase SQL Editor

-- Drop existing table if it exists
DROP TABLE IF EXISTS metal_pricing CASCADE;

-- Create metal_pricing table
CREATE TABLE metal_pricing (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    metal_type TEXT NOT NULL, -- 'gold' or 'silver'
    purity TEXT NOT NULL, -- '24k', '22k', '18k', '14k', etc.
    rate_per_gram NUMERIC(10, 2) NOT NULL, -- Rate per gram in INR
    base_rate_24k NUMERIC(10, 2), -- Base 24K rate (for gold) or base rate (for silver)
    multiplier NUMERIC(5, 3), -- Multiplier for this purity (e.g., 0.916 for 22K)
    is_active BOOLEAN DEFAULT true,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    CONSTRAINT unique_metal_purity UNIQUE (metal_type, purity)
);

-- Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_metal_pricing_metal_type ON metal_pricing(metal_type);
CREATE INDEX IF NOT EXISTS idx_metal_pricing_purity ON metal_pricing(purity);
CREATE INDEX IF NOT EXISTS idx_metal_pricing_active ON metal_pricing(is_active);

-- Create trigger for updated_at
CREATE OR REPLACE FUNCTION update_metal_pricing_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

CREATE TRIGGER update_metal_pricing_updated_at 
    BEFORE UPDATE ON metal_pricing
    FOR EACH ROW EXECUTE FUNCTION update_metal_pricing_updated_at();

-- Insert default gold rates (based on current market rates - update these with actual rates)
-- Base 24K rate: 12,712.78 (example - update with current market rate)
INSERT INTO metal_pricing (metal_type, purity, rate_per_gram, base_rate_24k, multiplier) VALUES
-- Gold rates
('gold', '24k', 12713.0, 12712.78, 1.000),
('gold', '23k', 12188.0, 12712.78, 0.958),
('gold', '22k', 11645.0, 12712.78, 0.916),
('gold', '21k', 11121.0, 12712.78, 0.875),
('gold', '20k', 10596.0, 12712.78, 0.833),
('gold', '19k', 10061.0, 12712.78, 0.791),
('gold', '18k', 9534.0, 12712.78, 0.750),
('gold', '17k', 9005.0, 12712.78, 0.708),
('gold', '16k', 8466.0, 12712.78, 0.666),
('gold', '15k', 7945.0, 12712.78, 0.625),
('gold', '14k', 7416.0, 12712.78, 0.583),
('gold', '13k', 6875.0, 12712.78, 0.541),
('gold', '12k', 6356.0, 12712.78, 0.500),
('gold', '11k', 5822.0, 12712.78, 0.458),
('gold', '10k', 5290.0, 12712.78, 0.416),
('gold', '9k', 4771.0, 12712.78, 0.375),
('gold', '8k', 4232.0, 12712.78, 0.333);

-- Grant permissions
GRANT SELECT ON metal_pricing TO authenticated;
GRANT SELECT ON metal_pricing TO anon;
GRANT ALL ON metal_pricing TO service_role;

-- Verify the table structure
SELECT column_name, data_type, is_nullable, column_default
FROM information_schema.columns 
WHERE table_name = 'metal_pricing' 
ORDER BY ordinal_position;

-- Verify inserted data
SELECT metal_type, purity, rate_per_gram, base_rate_24k, multiplier, updated_at
FROM metal_pricing
ORDER BY metal_type, 
         CASE 
           WHEN purity ~ '^\d+' THEN CAST(SUBSTRING(purity FROM '^(\d+)') AS INTEGER)
           ELSE 0
         END DESC;

