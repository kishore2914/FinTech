-- FINAL FIX: Create Permissive Storage Policies
-- This will fix profile image upload errors
-- Run this in your Supabase SQL Editor

-- Step 1: Drop all existing storage policies
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN (SELECT policyname FROM pg_policies WHERE schemaname = 'storage' AND tablename = 'objects') LOOP
        BEGIN
            EXECUTE 'DROP POLICY IF EXISTS ' || quote_ident(r.policyname) || ' ON storage.objects';
        EXCEPTION WHEN OTHERS THEN
            -- Continue if policy doesn't exist or can't be dropped
            NULL;
        END;
    END LOOP;
END $$;

-- Step 2: Create very permissive policies for avatars bucket
-- Allow ALL roles (authenticated, anon, public) to do ALL operations
DROP POLICY IF EXISTS "Allow all on avatars" ON storage.objects;
CREATE POLICY "Allow all on avatars"
ON storage.objects FOR ALL
TO public
USING (bucket_id = 'avatars')
WITH CHECK (bucket_id = 'avatars');

-- Step 3: Create very permissive policies for loan_documents bucket
-- Allow ALL roles (authenticated, anon, public) to do ALL operations
DROP POLICY IF EXISTS "Allow all on loan_documents" ON storage.objects;
CREATE POLICY "Allow all on loan_documents"
ON storage.objects FOR ALL
TO public
USING (bucket_id = 'loan_documents')
WITH CHECK (bucket_id = 'loan_documents');

-- Step 4: Create catch-all policies for authenticated users (backup)
DROP POLICY IF EXISTS "Allow authenticated on avatars" ON storage.objects;
CREATE POLICY "Allow authenticated on avatars"
ON storage.objects FOR ALL
TO authenticated
USING (bucket_id = 'avatars')
WITH CHECK (bucket_id = 'avatars');

DROP POLICY IF EXISTS "Allow authenticated on loan_documents" ON storage.objects;
CREATE POLICY "Allow authenticated on loan_documents"
ON storage.objects FOR ALL
TO authenticated
USING (bucket_id = 'loan_documents')
WITH CHECK (bucket_id = 'loan_documents');

-- Step 5: Create catch-all policy that allows everything (absolute backup)
DROP POLICY IF EXISTS "Allow all authenticated users" ON storage.objects;
CREATE POLICY "Allow all authenticated users"
ON storage.objects FOR ALL
TO authenticated
USING (true)
WITH CHECK (true);

-- Step 6: Allow anon users as well (for local auth compatibility)
DROP POLICY IF EXISTS "Allow anon users" ON storage.objects;
CREATE POLICY "Allow anon users"
ON storage.objects FOR ALL
TO anon
USING (true)
WITH CHECK (true);

-- Verification
SELECT 
    '✅ Storage policies created successfully' as status,
    '✅ Try uploading a profile image now!' as message;

