-- No-Auth Supabase Setup - Complete Solution
-- Run this in your Supabase SQL Editor

-- 1. Drop all existing tables and policies
DROP TABLE IF EXISTS users CASCADE;
DROP TABLE IF EXISTS loan_referrals CASCADE;
DROP TABLE IF EXISTS document_uploads CASCADE;
DROP TABLE IF EXISTS products CASCADE;
DROP TABLE IF EXISTS loan_applications CASCADE;
DROP TABLE IF EXISTS Admins CASCADE;
DROP TABLE IF EXISTS Merchants CASCADE;

-- 2. Create users table with password storage
CREATE TABLE users (
    id TEXT PRIMARY KEY,
    email TEXT UNIQUE NOT NULL,
    password_hash TEXT NOT NULL,
    role TEXT NOT NULL DEFAULT 'user' CHECK (role IN ('user', 'merchant', 'nbfc_admin', 'super_admin')),
    full_name TEXT NOT NULL,
    phone TEXT,
    address TEXT,
    avatar_url TEXT,
    is_first_login BOOLEAN DEFAULT true,
    last_login TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- 3. Create other essential tables
CREATE TABLE loan_referrals (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    applicant_name TEXT NOT NULL,
    loan_amount DECIMAL(15,2) NOT NULL,
    phone TEXT NOT NULL,
    email TEXT NOT NULL,
    merchant_id TEXT REFERENCES users(id),
    status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE TABLE document_uploads (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    applicant_name TEXT NOT NULL,
    document_type TEXT NOT NULL,
    file_name TEXT NOT NULL,
    file_path TEXT NOT NULL,
    public_url TEXT NOT NULL,
    uploaded_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE TABLE products (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    merchant_id TEXT REFERENCES users(id),
    name TEXT NOT NULL,
    description TEXT,
    category TEXT NOT NULL,
    price DECIMAL(10,2) NOT NULL,
    stock INTEGER NOT NULL DEFAULT 0,
    image_url TEXT,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE TABLE loan_applications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    applicant_name TEXT NOT NULL,
    loan_amount DECIMAL(15,2) NOT NULL,
    status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected', 'active', 'completed')),
    merchant_id TEXT REFERENCES users(id),
    referral_id UUID REFERENCES loan_referrals(id),
    remaining_amount DECIMAL(15,2),
    monthly_payment DECIMAL(15,2),
    next_payment_date DATE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE TABLE Admins (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    email TEXT UNIQUE NOT NULL,
    user_id TEXT UNIQUE REFERENCES users(id),
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE TABLE Merchants (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    email TEXT UNIQUE NOT NULL,
    user_id TEXT UNIQUE REFERENCES users(id),
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- 4. Disable RLS completely
ALTER TABLE users DISABLE ROW LEVEL SECURITY;
ALTER TABLE loan_referrals DISABLE ROW LEVEL SECURITY;
ALTER TABLE document_uploads DISABLE ROW LEVEL SECURITY;
ALTER TABLE products DISABLE ROW LEVEL SECURITY;
ALTER TABLE loan_applications DISABLE ROW LEVEL SECURITY;
ALTER TABLE Admins DISABLE ROW LEVEL SECURITY;
ALTER TABLE Merchants DISABLE ROW LEVEL SECURITY;

-- 5. Create storage bucket for documents
INSERT INTO storage.buckets (id, name, public) 
VALUES ('documents', 'documents', true)
ON CONFLICT (id) DO NOTHING;

-- 6. Set up storage policies
CREATE POLICY "Anyone can upload documents" ON storage.objects
    FOR INSERT WITH CHECK (bucket_id = 'documents');

CREATE POLICY "Anyone can view documents" ON storage.objects
    FOR SELECT USING (bucket_id = 'documents');

CREATE POLICY "Anyone can update documents" ON storage.objects
    FOR UPDATE USING (bucket_id = 'documents');

CREATE POLICY "Anyone can delete documents" ON storage.objects
    FOR DELETE USING (bucket_id = 'documents');

-- 7. Grant permissions
GRANT USAGE ON SCHEMA public TO authenticated;
GRANT ALL ON ALL TABLES IN SCHEMA public TO authenticated;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO authenticated;

-- 8. Create indexes for performance
CREATE INDEX idx_users_email ON users(email);
CREATE INDEX idx_users_role ON users(role);
CREATE INDEX idx_loan_referrals_merchant_id ON loan_referrals(merchant_id);
CREATE INDEX idx_document_uploads_applicant ON document_uploads(applicant_name);
CREATE INDEX idx_products_merchant_id ON products(merchant_id);

-- 9. Create updated_at trigger
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

CREATE TRIGGER update_users_updated_at BEFORE UPDATE ON users
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- 10. Test the setup
INSERT INTO users (id, email, password_hash, role, full_name, phone)
VALUES (
    'test_user_123',
    'test@example.com',
    'hashed_password_123',
    'user',
    'Test User',
    '1234567890'
);

-- 11. Clean up test data
DELETE FROM users WHERE id = 'test_user_123';

-- 12. Create a function to create users safely
CREATE OR REPLACE FUNCTION create_user_safe(
    user_id TEXT,
    user_email TEXT,
    user_password_hash TEXT,
    user_role TEXT DEFAULT 'user',
    user_name TEXT DEFAULT '',
    user_phone TEXT DEFAULT NULL
)
RETURNS BOOLEAN AS $$
BEGIN
    INSERT INTO users (id, email, password_hash, role, full_name, phone, is_first_login)
    VALUES (user_id, user_email, user_password_hash, user_role, user_name, user_phone, true)
    ON CONFLICT (email) DO UPDATE SET
        password_hash = EXCLUDED.password_hash,
        role = EXCLUDED.role,
        full_name = EXCLUDED.full_name,
        phone = EXCLUDED.phone,
        updated_at = NOW();
    
    RETURN TRUE;
EXCEPTION
    WHEN OTHERS THEN
        RAISE WARNING 'Error creating user: %', SQLERRM;
        RETURN FALSE;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 13. Grant execute permission
GRANT EXECUTE ON FUNCTION create_user_safe TO authenticated;






























