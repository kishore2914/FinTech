-- Fix Metal Pricing Table Structure and Add UPSERT Function
-- This ensures that when prices are updated, existing records are updated instead of creating duplicates
-- Run this in your Supabase SQL Editor

-- Step 1: Ensure unique constraint exists
ALTER TABLE metal_pricing 
DROP CONSTRAINT IF EXISTS unique_metal_purity;

ALTER TABLE metal_pricing 
ADD CONSTRAINT unique_metal_purity UNIQUE (metal_type, purity);

-- Step 2: Create a function to upsert (insert or update) metal pricing
CREATE OR REPLACE FUNCTION upsert_metal_pricing(
    p_metal_type TEXT,
    p_purity TEXT,
    p_price_per_gram NUMERIC
)
RETURNS void AS $$
BEGIN
    INSERT INTO metal_pricing (metal_type, purity, price_per_gram, updated_at)
    VALUES (p_metal_type, p_purity, p_price_per_gram, NOW())
    ON CONFLICT (metal_type, purity)
    DO UPDATE SET
        price_per_gram = EXCLUDED.price_per_gram,
        updated_at = NOW();
END;
$$ LANGUAGE plpgsql;

-- Step 3: Grant execute permission
GRANT EXECUTE ON FUNCTION upsert_metal_pricing TO authenticated;
GRANT EXECUTE ON FUNCTION upsert_metal_pricing TO service_role;

-- Step 4: Example usage (update existing or insert new)
-- SELECT upsert_metal_pricing('Gold', '24K', 13275.00);
-- SELECT upsert_metal_pricing('Gold', '22K', 12159.00);
-- SELECT upsert_metal_pricing('Silver', '999', 78.00);

-- Step 5: Create a trigger to prevent duplicate inserts (backup safety)
CREATE OR REPLACE FUNCTION prevent_duplicate_metal_pricing()
RETURNS TRIGGER AS $$
BEGIN
    -- If a record with same metal_type and purity exists, update it instead
    IF EXISTS (
        SELECT 1 FROM metal_pricing 
        WHERE metal_type = NEW.metal_type 
        AND purity = NEW.purity
        AND id != NEW.id
    ) THEN
        UPDATE metal_pricing
        SET 
            price_per_gram = NEW.price_per_gram,
            updated_at = NOW()
        WHERE metal_type = NEW.metal_type 
        AND purity = NEW.purity;
        
        RETURN NULL; -- Cancel the insert
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Drop trigger if exists
DROP TRIGGER IF EXISTS check_duplicate_metal_pricing ON metal_pricing;

-- Create trigger (runs before insert)
CREATE TRIGGER check_duplicate_metal_pricing
BEFORE INSERT ON metal_pricing
FOR EACH ROW
EXECUTE FUNCTION prevent_duplicate_metal_pricing();

-- Step 6: Verify the setup
SELECT 
    constraint_name,
    constraint_type
FROM information_schema.table_constraints
WHERE table_name = 'metal_pricing'
AND constraint_type = 'UNIQUE';

