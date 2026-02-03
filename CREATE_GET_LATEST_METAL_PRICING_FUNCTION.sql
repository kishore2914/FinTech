-- Create RPC Function to Get Latest Metal Pricing (No Duplicates)
-- This function returns only the most recent record for each metal_type + purity combination
-- Run this in your Supabase SQL Editor

CREATE OR REPLACE FUNCTION get_latest_metal_pricing()
RETURNS TABLE (
    id UUID,
    metal_type TEXT,
    purity TEXT,
    price_per_gram NUMERIC,
    updated_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE
) AS $$
BEGIN
    RETURN QUERY
    SELECT DISTINCT ON (metal_type, purity)
        mp.id,
        mp.metal_type,
        mp.purity,
        mp.price_per_gram,
        mp.updated_at,
        mp.created_at
    FROM metal_pricing mp
    ORDER BY mp.metal_type, mp.purity, mp.updated_at DESC, mp.created_at DESC;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Grant execute permission
GRANT EXECUTE ON FUNCTION get_latest_metal_pricing() TO authenticated;
GRANT EXECUTE ON FUNCTION get_latest_metal_pricing() TO anon;
GRANT EXECUTE ON FUNCTION get_latest_metal_pricing() TO service_role;

-- Test the function
-- SELECT * FROM get_latest_metal_pricing() ORDER BY metal_type, purity;

