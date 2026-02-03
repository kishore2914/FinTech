# Fix Metal Pricing Duplicates Issue

## Problem

The `metal_pricing` table has accumulated many duplicate records for the same `metal_type` + `purity` combinations. This happens because:

1. **New records are INSERTED instead of UPDATED**: When prices change, new rows are added instead of updating existing ones
2. **Missing or unenforced unique constraint**: The table may not have a proper unique constraint on `(metal_type, purity)`
3. **Historical data accumulation**: Over time, this creates hundreds of duplicate records

## Current Behavior

The app code already handles duplicates correctly:
- Orders records by `updated_at DESC` (most recent first)
- Keeps only the first occurrence for each `metal_type + purity` combination
- Skips subsequent duplicates

However, processing hundreds of duplicate records is inefficient and creates excessive log output.

## Solution

### Step 1: Clean Up Existing Duplicates

Run `CLEANUP_METAL_PRICING_DUPLICATES.sql` in Supabase SQL Editor:

```sql
-- This will:
-- 1. Identify all duplicates
-- 2. Keep only the most recent record for each metal_type + purity
-- 3. Remove all old duplicates
-- 4. Add a unique constraint to prevent future duplicates
```

### Step 2: Prevent Future Duplicates

Run `FIX_METAL_PRICING_UPSERT.sql` in Supabase SQL Editor:

```sql
-- This will:
-- 1. Add/verify unique constraint on (metal_type, purity)
-- 2. Create an UPSERT function for safe updates
-- 3. Add a trigger to prevent duplicate inserts
```

### Step 3: Use UPSERT When Updating Prices

When updating metal prices (via admin panel or API), use the UPSERT function:

```sql
-- Instead of INSERT, use:
SELECT upsert_metal_pricing('Gold', '24K', 13275.00);
SELECT upsert_metal_pricing('Silver', '999', 78.00);
```

This will:
- **Update** existing records if they exist
- **Insert** new records only if they don't exist
- **Prevent** duplicate creation

## Optional: Optimize Query Performance

Run `CREATE_GET_LATEST_METAL_PRICING_FUNCTION.sql` to create a database function that returns only the latest records (no duplicates):

```sql
-- This creates a function that uses DISTINCT ON at the database level
-- More efficient than processing duplicates in application code
```

## Verification

After running the cleanup scripts, verify:

```sql
-- Check for remaining duplicates (should return 0 rows)
SELECT 
    metal_type, 
    purity, 
    COUNT(*) as count
FROM metal_pricing
GROUP BY metal_type, purity
HAVING COUNT(*) > 1;

-- Check unique constraint exists
SELECT constraint_name, constraint_type
FROM information_schema.table_constraints
WHERE table_name = 'metal_pricing'
AND constraint_type = 'UNIQUE';
```

## Expected Result

After cleanup:
- ✅ Only one record per `metal_type + purity` combination
- ✅ Unique constraint prevents future duplicates
- ✅ Faster query performance
- ✅ Cleaner log output
- ✅ UPSERT function for safe price updates

