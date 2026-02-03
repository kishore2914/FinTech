-- Fix RLS policies for loan applications
-- This script adds the missing policies to allow loan application creation

-- 1. Drop existing restrictive policies
DROP POLICY IF EXISTS "Superadmins can manage all loan applications" ON loan_applications;

-- 2. Create comprehensive RLS policies for loan_applications table

-- Allow users to create their own loan applications
CREATE POLICY "Users can create loan applications" ON loan_applications
    FOR INSERT WITH CHECK (
        user_id = auth.uid() OR user_id IS NULL
    );

-- Allow users to read their own loan applications
CREATE POLICY "Users can read own loan applications" ON loan_applications
    FOR SELECT USING (
        user_id = auth.uid()
    );

-- Allow users to update their own loan applications (for status updates)
CREATE POLICY "Users can update own loan applications" ON loan_applications
    FOR UPDATE USING (
        user_id = auth.uid()
    );

-- Allow merchants to read loan applications for their products
CREATE POLICY "Merchants can read their loan applications" ON loan_applications
    FOR SELECT USING (
        merchant_id = auth.uid() OR
        EXISTS (
            SELECT 1 FROM products 
            WHERE products.id = loan_applications.product_id 
            AND products.merchant_id = auth.uid()
        )
    );

-- Allow NBFC admins to read all loan applications
CREATE POLICY "NBFC admins can read all loan applications" ON loan_applications
    FOR SELECT USING (
        EXISTS (
            SELECT 1 FROM users 
            WHERE id = auth.uid() AND role = 'nbfc_admin'
        )
    );

-- Allow NBFC admins to update loan applications (for approval/rejection)
CREATE POLICY "NBFC admins can update loan applications" ON loan_applications
    FOR UPDATE USING (
        EXISTS (
            SELECT 1 FROM users 
            WHERE id = auth.uid() AND role = 'nbfc_admin'
        )
    );

-- Allow superadmins to manage all loan applications
CREATE POLICY "Superadmins can manage all loan applications" ON loan_applications
    FOR ALL USING (
        EXISTS (
            SELECT 1 FROM users 
            WHERE id = auth.uid() AND role = 'super_admin'
        )
    );

-- 3. Also fix products table policies to allow reading for all users
DROP POLICY IF EXISTS "Merchants can manage own products" ON products;

-- Allow anyone to read active products
CREATE POLICY "Anyone can read active products" ON products
    FOR SELECT USING (is_active = true);

-- Allow merchants to manage their own products
CREATE POLICY "Merchants can manage own products" ON products
    FOR ALL USING (
        merchant_id = auth.uid() OR
        EXISTS (
            SELECT 1 FROM users 
            WHERE id = auth.uid() AND role IN ('nbfc_admin', 'super_admin')
        )
    );

-- 4. Fix users table policies to allow user creation
DROP POLICY IF EXISTS "Users can read own data" ON users;
DROP POLICY IF EXISTS "Users can update own data" ON users;

-- Allow users to read their own data
CREATE POLICY "Users can read own data" ON users
    FOR SELECT USING (id = auth.uid());

-- Allow users to update their own data
CREATE POLICY "Users can update own data" ON users
    FOR UPDATE USING (id = auth.uid());

-- Allow user creation (for signup)
CREATE POLICY "Allow user creation" ON users
    FOR INSERT WITH CHECK (true);

-- Allow admins to read all users
CREATE POLICY "Admins can read all users" ON users
    FOR SELECT USING (
        EXISTS (
            SELECT 1 FROM users 
            WHERE id = auth.uid() AND role IN ('nbfc_admin', 'super_admin')
        )
    );

-- 5. Fix referrals table policies
DROP POLICY IF EXISTS "Merchants can read own referrals" ON referrals;
DROP POLICY IF EXISTS "Merchants can create referrals" ON referrals;

-- Allow merchants to manage their own referrals
CREATE POLICY "Merchants can manage own referrals" ON referrals
    FOR ALL USING (
        merchant_id = auth.uid() OR
        EXISTS (
            SELECT 1 FROM users 
            WHERE id = auth.uid() AND role IN ('nbfc_admin', 'super_admin')
        )
    );

-- 6. Grant necessary permissions
GRANT USAGE ON SCHEMA public TO authenticated;
GRANT ALL ON ALL TABLES IN SCHEMA public TO authenticated;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO authenticated;

-- 7. Create indexes for better performance
CREATE INDEX IF NOT EXISTS idx_loan_applications_user_id ON loan_applications(user_id);
CREATE INDEX IF NOT EXISTS idx_loan_applications_merchant_id ON loan_applications(merchant_id);
CREATE INDEX IF NOT EXISTS idx_loan_applications_status ON loan_applications(status);
CREATE INDEX IF NOT EXISTS idx_loan_applications_created_at ON loan_applications(created_at);

-- 8. Verification queries (optional - for debugging)
-- SELECT * FROM pg_policies WHERE tablename = 'loan_applications';
-- SELECT * FROM pg_policies WHERE tablename = 'products';
-- SELECT * FROM pg_policies WHERE tablename = 'users';




























