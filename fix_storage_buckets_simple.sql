-- Fix Storage Buckets and RLS Policies for Profile Images
-- This version works with LOCAL AUTHENTICATION (no auth.uid())
-- Run this in your Supabase SQL Editor

-- STEP 1: Create the avatars bucket in Supabase Dashboard
-- Go to: Storage > Create a new bucket
-- Bucket name: "avatars"
-- Public: Yes (recommended for profile images)
-- File size limit: 5MB (recommended)
-- Allowed MIME types: image/*

-- STEP 2: Drop existing policies (if any) to avoid conflicts
DROP POLICY IF EXISTS "Allow authenticated uploads to avatars" ON storage.objects;
DROP POLICY IF EXISTS "Allow authenticated updates to avatars" ON storage.objects;
DROP POLICY IF EXISTS "Allow authenticated reads from avatars" ON storage.objects;
DROP POLICY IF EXISTS "Allow authenticated deletes from avatars" ON storage.objects;
DROP POLICY IF EXISTS "Public can read profile images" ON storage.objects;
DROP POLICY IF EXISTS "Allow authenticated uploads to loan_documents" ON storage.objects;
DROP POLICY IF EXISTS "Allow authenticated updates to loan_documents" ON storage.objects;
DROP POLICY IF EXISTS "Allow authenticated reads from loan_documents" ON storage.objects;

-- STEP 3: Create permissive policies for avatars bucket (works with local auth)
-- These policies allow any authenticated user to manage files in the avatars bucket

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

-- Allow public read access (for displaying profile images)
CREATE POLICY "Public can read profile images"
ON storage.objects FOR SELECT
TO public
USING (bucket_id = 'avatars');

-- STEP 4: Fix RLS policies for loan_documents bucket (fallback bucket)
-- These policies allow authenticated users to upload profile images to loan_documents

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

-- STEP 5: Alternative - If the above doesn't work, disable RLS for storage buckets
-- WARNING: This is less secure but works with local authentication
-- Uncomment the lines below ONLY if Step 3 and 4 don't work:

/*
-- Disable RLS for avatars bucket
ALTER TABLE storage.objects DISABLE ROW LEVEL SECURITY WHERE bucket_id = 'avatars';

-- Disable RLS for loan_documents bucket (for profile images path only)
-- Note: This affects all loan_documents, use with caution
-- ALTER TABLE storage.objects DISABLE ROW LEVEL SECURITY WHERE bucket_id = 'loan_documents';
*/

-- VERIFICATION:
-- After running this script:
-- 1. Make sure the "avatars" bucket exists in Storage > Buckets
-- 2. Check Storage > Policies to verify policies are created
-- 3. Test image upload in the app
-- 4. If still getting errors, uncomment Step 5 (last resort)

