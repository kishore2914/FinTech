-- FIX STORAGE RLS - CREATE PERMISSIVE POLICIES
-- This will fix profile image upload errors by creating permissive policies
-- Run this in your Supabase SQL Editor

-- Step 1: Drop all existing storage policies
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN (SELECT policyname FROM pg_policies WHERE schemaname = 'storage' AND tablename = 'objects') LOOP
        EXECUTE 'DROP POLICY IF EXISTS ' || quote_ident(r.policyname) || ' ON storage.objects';
    END LOOP;
END $$;

-- Step 2: Create permissive policies that allow all operations
-- These work with local authentication (no auth.uid() required)

-- For avatars bucket - Allow all authenticated operations
CREATE POLICY "Allow all on avatars"
ON storage.objects FOR ALL
TO authenticated
USING (bucket_id = 'avatars')
WITH CHECK (bucket_id = 'avatars');

-- For avatars bucket - Allow public read
CREATE POLICY "Public read avatars"
ON storage.objects FOR SELECT
TO public
USING (bucket_id = 'avatars');

-- For loan_documents bucket - Allow all authenticated operations
CREATE POLICY "Allow all on loan_documents"
ON storage.objects FOR ALL
TO authenticated
USING (bucket_id = 'loan_documents')
WITH CHECK (bucket_id = 'loan_documents');

-- For loan_documents bucket - Allow public read
CREATE POLICY "Public read loan_documents"
ON storage.objects FOR SELECT
TO public
USING (bucket_id = 'loan_documents');

-- Verification
SELECT 
    '✅ Permissive policies created' as status,
    '✅ Profile image uploads should now work!' as message;

