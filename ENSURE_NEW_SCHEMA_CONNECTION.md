# Ensuring User Home Screen Uses New Products Schema

## ✅ Code Changes Already Made

### 1. **Product Fetching (`supabase_service.dart`)**
- ✅ `fetchActiveProducts()` now filters out old schema products
- ✅ Checks for UUID merchant_id and `stock_qty` field
- ✅ Rejects products with TEXT merchant_id or old `stock` field only

### 2. **User Home Screen (`user_home_screen.dart`)**
- ✅ Calls `fetchActiveProducts()` which uses new schema
- ✅ Updated to display new schema fields:
  - Uses `stock_qty` instead of `stock`
  - Shows `metal_type` in product cards
  - Shows `purity` and `gemstone` in descriptions
  - Displays `weight` when available
- ✅ Enhanced logging to verify new schema products

## 🔧 CRITICAL: Database Migration Required

**You MUST run the SQL migration script in Supabase:**

### Step 1: Create user_profiles table (if not exists)
Run: `create_user_profiles_table.sql`

### Step 2: Force migrate products table
Run: `FORCE_MIGRATE_TO_NEW_SCHEMA.sql`

This script will:
- ✅ Drop the old products table completely
- ✅ Create new products table with new schema
- ✅ Verify the migration was successful

## 🐛 Troubleshooting

If you're still seeing old products:

1. **Check Console Logs**: Look for these messages:
   - `✅ Filtered to X products from NEW schema`
   - `❌ Filtered out X products from OLD schema`
   - `⚠️ FILTERED OUT (old schema)`

2. **Verify Database Schema**:
   ```sql
   -- Run in Supabase SQL Editor
   SELECT column_name, data_type 
   FROM information_schema.columns 
   WHERE table_name = 'products' AND column_name = 'merchant_id';
   ```
   - Should show: `data_type = 'uuid'` (NOT 'text')

3. **Check if old products still exist**:
   ```sql
   -- Count products with TEXT merchant_id (old schema)
   SELECT COUNT(*) 
   FROM products 
   WHERE merchant_id::text != merchant_id::uuid::text;
   ```

4. **Verify new schema fields exist**:
   ```sql
   SELECT column_name 
   FROM information_schema.columns 
   WHERE table_name = 'products' 
   AND column_name IN ('stock_qty', 'purity', 'metal_type', 'weight', 'gemstone');
   ```
   - All these columns should exist

## 📝 Current Filtering Logic

The code now filters products based on:
1. **merchant_id format**: Must be UUID (not TEXT)
2. **Field presence**: Must have `stock_qty` OR merchant_id must be UUID format
3. **Old schema rejection**: Products with `stock` but no `stock_qty` are filtered out

## 🎯 Final Steps

1. **Run migration SQL** (most important!)
2. **Insert test product** with new schema:
   ```sql
   INSERT INTO products (
       merchant_id, name, price, stock_qty, 
       purity, metal_type, weight, is_active
   ) VALUES (
       'uuid-from-user_profiles',
       'Test Product',
       10000.00,
       5,
       '22K',
       'Gold',
       10.5,
       true
   );
   ```
3. **Check app** - you should see the test product
4. **Verify console logs** - should show products being loaded

## ✅ Success Indicators

You'll know it's working when:
- Console shows: `✅ Filtered to X products from NEW schema`
- Products display `metal_type` (e.g., "Gold", "Silver", "Platinum")
- Products show `purity` and `gemstone` in descriptions
- Stock indicator uses `stock_qty` field
- No old schema warnings in logs
























