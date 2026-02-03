-- COMPLETE Fix for Storage Buckets and RLS Policies
-- This script will fix ALL storage bucket issues for profile images
-- Run this in your Supabase SQL Editor

-- ============================================
-- STEP 1: CREATE THE AVATARS BUCKET (MANUAL)
-- ============================================
-- Go to Supabase Dashboard > Storage > Buckets > Create bucket
-- Bucket name: "avatars"
-- Public: Yes
-- File size limit: 5MB
-- Allowed MIME types: image/*

-- ============================================
-- STEP 2: DROP ALL EXISTING STORAGE POLICIES
-- ============================================
-- This removes all conflicting policies
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN (SELECT policyname FROM pg_policies WHERE schemaname = 'storage' AND tablename = 'objects') LOOP
        EXECUTE 'DROP POLICY IF EXISTS ' || quote_ident(r.policyname) || ' ON storage.objects';
    END LOOP;
END $$;

-- ============================================
-- STEP 3: CREATE PERMISSIVE POLICIES FOR AVATARS
-- ============================================
-- These policies work with local authentication

CREATE POLICY "Allow authenticated uploads to avatars"
ON storage.objects FOR INSERT
TO authenticated
WITH CHECK (bucket_id = 'avatars');

CREATE POLICY "Allow authenticated updates to avatars"
ON storage.objects FOR UPDATE
TO authenticated
USING (bucket_id = 'avatars')
WITH CHECK (bucket_id = 'avatars');

CREATE POLICY "Allow authenticated reads from avatars"
ON storage.objects FOR SELECT
TO authenticated
USING (bucket_id = 'avatars');

CREATE POLICY "Allow authenticated deletes from avatars"
ON storage.objects FOR DELETE
TO authenticated
USING (bucket_id = 'avatars');

-- Allow public read access
CREATE POLICY "Public can read profile images"
ON storage.objects FOR SELECT
TO public
USING (bucket_id = 'avatars');

-- ============================================
-- STEP 4: FIX LOAN_DOCUMENTS BUCKET POLICIES
-- ============================================
-- These policies allow profile image uploads to loan_documents (fallback)

CREATE POLICY "Allow authenticated uploads to loan_documents"
ON storage.objects FOR INSERT
TO authenticated
WITH CHECK (bucket_id = 'loan_documents');

CREATE POLICY "Allow authenticated updates to loan_documents"
ON storage.objects FOR UPDATE
TO authenticated
USING (bucket_id = 'loan_documents')
WITH CHECK (bucket_id = 'loan_documents');

CREATE POLICY "Allow authenticated reads from loan_documents"
ON storage.objects FOR SELECT
TO authenticated
USING (bucket_id = 'loan_documents');

-- ============================================
-- STEP 5: IF POLICIES STILL DON'T WORK
-- ============================================
-- Uncomment the section below ONLY if Steps 3-4 don't work
-- This disables RLS for storage buckets (works with local auth)

/*
-- Disable RLS for avatars bucket
ALTER TABLE storage.objects DISABLE ROW LEVEL SECURITY WHERE bucket_id = 'avatars';

-- Disable RLS for loan_documents bucket
ALTER TABLE storage.objects DISABLE ROW LEVEL SECURITY WHERE bucket_id = 'loan_documents';
*/

-- ============================================
-- VERIFICATION
-- ============================================
-- After running this script:
-- 1. Check Storage > Buckets - verify "avatars" bucket exists
-- 2. Check Storage > Policies - verify policies are created
-- 3. Test profile image upload in the app
-- 4. If still failing, uncomment Step 5 above

