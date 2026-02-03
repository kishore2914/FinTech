# 🔍 DEBUG: Product Visibility Issue

## 🚨 Problem
Products added by merchants are not appearing in the user home screen.

## 🛠️ Debugging Steps

### Step 1: Check Database Connection
1. Open the app and go to User Home Screen
2. Click the **WiFi icon** (🔗) in the top right
3. Check the console output for:
   - ✅ "Database connection test complete!"
   - ❌ Any error messages

### Step 2: Add Test Product
1. Click the **Bug icon** (🐛) in the top right
2. Wait for "Test product added, now refreshing..."
3. Check if the test product appears

### Step 3: Verify Product Flow
1. Click the **Verified icon** (✅) in the top right
2. Check console output for:
   - 📊 Total products in database
   - ✅ Active products count
   - 🏪 Products with merchant_id

### Step 4: Manual Refresh
1. Click the **Refresh icon** (🔄) in the top right
2. Check console output for detailed loading steps

## 🔍 What to Look For

### ✅ Success Indicators
- "Supabase configured: true"
- "✅ Loaded X products from Supabase"
- Products appear in the UI

### ❌ Error Indicators
- "Supabase configured: false"
- "⚠️ NO PRODUCTS FOUND!"
- "❌ Error getting products directly"
- "Database connection test failed"

## 🛠️ Common Issues & Solutions

### Issue 1: Supabase Not Configured
**Symptoms**: "Supabase configured: false"
**Solution**: Check Supabase configuration in `supabase_service.dart`

### Issue 2: RLS Policy Blocking
**Symptoms**: "Permission denied" or "row-level security" errors
**Solution**: Run the RLS fix script in Supabase SQL editor

### Issue 3: No Products in Database
**Symptoms**: "📊 Total products in database: 0"
**Solution**: 
1. Add a product as a merchant
2. Check if it's stored in Supabase
3. Verify the merchant_id is correct

### Issue 4: Products Not Active
**Symptoms**: Products exist but "Active products: 0"
**Solution**: Check if products have `is_active = true`

## 📋 Quick Fix Commands

### 1. Test Database Connection
```dart
// In user home screen, click WiFi icon
await sb.testDatabaseConnection();
```

### 2. Add Test Product
```dart
// In user home screen, click Bug icon
await sb.addTestProduct();
```

### 3. Verify Product Flow
```dart
// In user home screen, click Verified icon
await sb.verifyProductFlow();
```

## 🎯 Expected Results

### After Adding Test Product
- Console should show: "✅ Test product added successfully!"
- User home screen should show the test product
- Product should have: name, price, category, merchant_id

### After Database Test
- Console should show: "✅ Database connection test complete!"
- Should show product counts and access permissions
- No error messages

## 🚨 If Still Not Working

1. **Check Supabase Dashboard**: Go to your Supabase project dashboard
2. **Check Products Table**: Look for products in the `products` table
3. **Check RLS Policies**: Ensure policies allow reading products
4. **Check User Authentication**: Ensure user is properly authenticated

## 📞 Next Steps

If the issue persists after following these steps:
1. Share the console output from the debugging steps
2. Check the Supabase dashboard for products
3. Verify RLS policies are correctly set
4. Check if there are any network connectivity issues




























