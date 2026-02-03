# Metal Pricing Setup Guide

This guide explains how to set up and use the metal pricing feature that fetches gold and silver rates from Supabase instead of using hardcoded values.

## Overview

The app now fetches metal pricing rates (gold, silver) from a `metal_pricing` table in Supabase. This allows you to:
- Update rates dynamically without app updates
- Support multiple metal types (gold, silver, etc.)
- Support different purity levels (24K, 22K, 18K, 14K, etc.)
- Cache rates for 30 minutes to reduce database calls

## Setup Steps

### 1. Create the Metal Pricing Table

Run the SQL script in your Supabase SQL Editor:

```sql
-- Run CREATE_METAL_PRICING_TABLE.sql
```

This will:
- Create the `metal_pricing` table
- Insert default gold rates for all karat levels
- Set up indexes for performance
- Grant necessary permissions

### 2. Update Rates

To update metal rates, you can either:

**Option A: Update via Supabase Dashboard**
1. Go to Supabase Dashboard → Table Editor → `metal_pricing`
2. Edit the `rate_per_gram` column for the desired purity
3. Click Save

**Option B: Update via SQL**
```sql
-- Update 24K gold rate
UPDATE metal_pricing 
SET rate_per_gram = 13000.00, 
    base_rate_24k = 13000.00,
    updated_at = NOW()
WHERE metal_type = 'gold' AND purity = '24k';

-- Update 22K gold rate
UPDATE metal_pricing 
SET rate_per_gram = 11880.00,
    updated_at = NOW()
WHERE metal_type = 'gold' AND purity = '22k';

-- Update 14K gold rate (as shown in your app)
UPDATE metal_pricing 
SET rate_per_gram = 7416.00,
    updated_at = NOW()
WHERE metal_type = 'gold' AND purity = '14k';
```

### 3. Add Silver Rates (Optional)

If you want to support silver products:

```sql
-- Insert silver rates (example - adjust based on market rates)
INSERT INTO metal_pricing (metal_type, purity, rate_per_gram, base_rate_24k, multiplier) VALUES
('silver', '999', 85.50, 85.50, 1.000),
('silver', '925', 79.08, 85.50, 0.925),
('silver', '900', 76.95, 85.50, 0.900);
```

## How It Works

### Data Flow

1. **App Startup**: When the product detail screen loads, it fetches metal pricing from Supabase
2. **Caching**: Rates are cached for 30 minutes to reduce database calls
3. **Rate Lookup**: When calculating product prices, the app:
   - First tries to find the rate in the cached Supabase data
   - Falls back to hardcoded rates if Supabase data is unavailable
   - Logs which source was used for debugging

### Code Structure

**SupabaseService** (`lib/src/data/supabase_service.dart`):
- `fetchMetalPricing()`: Fetches all active metal pricing records
- `getMetalRatePerGram()`: Gets rate for a specific metal type and purity
- Caching mechanism with 30-minute validity

**ProductDetailScreen** (`lib/src/screens/user/product_detail_screen.dart`):
- `_fetchMetalPricing()`: Loads pricing data on screen initialization
- `_getRatePerGram()`: Uses Supabase rates with fallback to hardcoded values

## Testing

1. **Verify Table Creation**:
   ```sql
   SELECT * FROM metal_pricing ORDER BY metal_type, purity;
   ```

2. **Test Rate Fetching**:
   - Open a product detail screen
   - Check debug console for: `✅ Metal pricing loaded: X metal types`
   - Verify the rate shown matches the database value

3. **Test Rate Updates**:
   - Update a rate in Supabase
   - Force refresh the app (or wait 30 minutes for cache to expire)
   - Verify the new rate is displayed

## Troubleshooting

### Rates Not Updating

**Issue**: App still shows old rates after updating in Supabase

**Solutions**:
1. Wait 30 minutes for cache to expire, or
2. Force refresh by restarting the app, or
3. Clear app data and restart

### Table Not Found Error

**Issue**: `metal_pricing table does not exist`

**Solution**: Run `CREATE_METAL_PRICING_TABLE.sql` in Supabase SQL Editor

### Rates Showing as Fallback Values

**Issue**: App uses hardcoded rates instead of Supabase rates

**Possible Causes**:
1. Metal pricing table doesn't exist
2. No matching purity found in database
3. Network error fetching data

**Check**:
- Verify table exists: `SELECT * FROM metal_pricing;`
- Check debug logs for error messages
- Verify RLS policies allow SELECT access

### RLS (Row Level Security) Issues

If you get permission errors, ensure RLS policies allow reading:

```sql
-- Allow authenticated users to read
CREATE POLICY "Allow authenticated read" ON metal_pricing
FOR SELECT TO authenticated USING (true);

-- Allow anonymous users to read (if needed)
CREATE POLICY "Allow anon read" ON metal_pricing
FOR SELECT TO anon USING (true);
```

## Best Practices

1. **Update Rates Regularly**: Update rates daily or as market conditions change
2. **Monitor Cache**: The 30-minute cache reduces load but means updates take up to 30 minutes to appear
3. **Backup Rates**: Keep a backup of current rates before bulk updates
4. **Test Changes**: Always test rate changes in a development environment first
5. **Log Updates**: Consider adding an audit log table to track rate changes

## Example: Bulk Update All Gold Rates

```sql
-- Update all gold rates based on new 24K base rate
UPDATE metal_pricing 
SET rate_per_gram = base_rate_24k * multiplier,
    updated_at = NOW()
WHERE metal_type = 'gold' AND is_active = true;

-- First update the base 24K rate
UPDATE metal_pricing 
SET rate_per_gram = 13000.00,
    base_rate_24k = 13000.00,
    updated_at = NOW()
WHERE metal_type = 'gold' AND purity = '24k';

-- Then update all other rates
UPDATE metal_pricing 
SET rate_per_gram = 13000.00 * multiplier,
    updated_at = NOW()
WHERE metal_type = 'gold' AND purity != '24k';
```

## Support

If you encounter issues:
1. Check Supabase logs for errors
2. Verify table structure matches the SQL script
3. Check RLS policies
4. Review debug logs in the app console

