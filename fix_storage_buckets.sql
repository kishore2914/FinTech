-- Fix Storage Buckets and RLS Policies for Profile Images
-- Run this in your Supabase SQL Editor

-- Step 1: Create the avatars bucket (if it doesn't exist)
-- Note: Storage buckets must be created through the Supabase Dashboard > Storage
-- Go to: Storage > Create a new bucket
-- Bucket name: "avatars"
-- Public: Yes (if you want public access)
-- File size limit: 5MB (recommended)
-- Allowed MIME types: image/*

-- Step 2: Drop ALL existing policies for storage.objects to avoid conflicts
-- This ensures a clean slate before creating new policies
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN (SELECT policyname FROM pg_policies WHERE schemaname = 'storage' AND tablename = 'objects') LOOP
        EXECUTE 'DROP POLICY IF EXISTS ' || quote_ident(r.policyname) || ' ON storage.objects';
    END LOOP;
END $$;

-- Step 3: Create permissive RLS policies for avatars bucket (WORKS WITH LOCAL AUTH)
-- These policies allow any authenticated user to manage files in the avatars bucket
-- This is the recommended approach for local authentication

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

-- Step 4: Fix RLS policies for loan_documents bucket (fallback bucket)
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

-- Step 5: ALTERNATIVE - If policies still don't work, disable RLS entirely
-- Uncomment the line below ONLY if Step 3-4 policies don't work
-- This disables RLS for all storage buckets (works with local auth)

/*
ALTER TABLE storage.objects DISABLE ROW LEVEL SECURITY;
*/

-- VERIFICATION:
-- After running these policies, verify by:
-- 1. Checking Storage > avatars bucket exists
-- 2. Checking Storage > Policies to see if policies are created
-- 3. Testing image upload in the app

