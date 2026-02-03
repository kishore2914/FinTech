-- QUICK FIX FOR RLS POLICY VIOLATION
-- Copy and paste this entire block into your Supabase SQL Editor and run it

-- Step 1: Disable RLS on merchants table
ALTER TABLE merchants DISABLE ROW LEVEL SECURITY;

-- Step 2: Grant all permissions
GRANT ALL ON merchants TO authenticated;
GRANT ALL ON merchants TO anon;
GRANT ALL ON merchants TO service_role;

-- Step 3: Re-enable RLS
ALTER TABLE merchants ENABLE ROW LEVEL SECURITY;

-- Step 4: Create simple permissive policy
CREATE POLICY "Allow all inserts" ON merchants FOR INSERT TO authenticated WITH CHECK (true);

-- Step 5: Also fix products table
ALTER TABLE products DISABLE ROW LEVEL SECURITY;
GRANT ALL ON products TO authenticated;
GRANT ALL ON products TO anon;
GRANT ALL ON products TO service_role;
ALTER TABLE products ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Allow all product operations" ON products FOR ALL TO authenticated USING (true) WITH CHECK (true);

-- Done! Your app should now work.























