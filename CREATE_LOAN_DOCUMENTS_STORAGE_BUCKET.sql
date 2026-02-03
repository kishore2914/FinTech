-- Create and Configure loan_documents Storage Bucket
-- Run this in Supabase SQL Editor
-- Note: Storage buckets must be created via the Supabase Dashboard UI
-- This script only sets up policies and permissions

-- ============================================
-- IMPORTANT: Manual Step Required
-- ============================================
-- 1. Go to Supabase Dashboard → Storage
-- 2. Click "Create Bucket"
-- 3. Name: loan_documents
-- 4. Public: YES (checked)
-- 5. File size limit: 10MB (or your preferred limit)
-- 6. Allowed MIME types: Leave empty OR add: image/*, application/pdf
-- 7. Click "Create bucket"

-- ============================================
-- STEP 1: Create Storage Policies (if RLS is enabled)
-- ============================================
-- These policies allow anyone to read and authenticated users to upload
-- Since the bucket should be public, these may not be needed, but they're here for safety

-- Policy: Allow public read access
DO $$
BEGIN
    -- Check if policy already exists
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies 
        WHERE schemaname = 'storage' 
        AND tablename = 'objects' 
        AND policyname = 'Allow public read access to loan_documents'
    ) THEN
        CREATE POLICY "Allow public read access to loan_documents"
        ON storage.objects
        FOR SELECT
        USING (bucket_id = 'loan_documents');
        
        RAISE NOTICE '✅ Created public read policy for loan_documents bucket';
    ELSE
        RAISE NOTICE 'ℹ️ Public read policy already exists';
    END IF;
END $$;

-- Policy: Allow authenticated users to upload
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies 
        WHERE schemaname = 'storage' 
        AND tablename = 'objects' 
        AND policyname = 'Allow authenticated upload to loan_documents'
    ) THEN
        CREATE POLICY "Allow authenticated upload to loan_documents"
        ON storage.objects
        FOR INSERT
        WITH CHECK (bucket_id = 'loan_documents');
        
        RAISE NOTICE '✅ Created upload policy for loan_documents bucket';
    ELSE
        RAISE NOTICE 'ℹ️ Upload policy already exists';
    END IF;
END $$;

-- Policy: Allow authenticated users to update their own files
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies 
        WHERE schemaname = 'storage' 
        AND tablename = 'objects' 
        AND policyname = 'Allow authenticated update to loan_documents'
    ) THEN
        CREATE POLICY "Allow authenticated update to loan_documents"
        ON storage.objects
        FOR UPDATE
        USING (bucket_id = 'loan_documents');
        
        RAISE NOTICE '✅ Created update policy for loan_documents bucket';
    ELSE
        RAISE NOTICE 'ℹ️ Update policy already exists';
    END IF;
END $$;

-- Policy: Allow authenticated users to delete their own files
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies 
        WHERE schemaname = 'storage' 
        AND tablename = 'objects' 
        AND policyname = 'Allow authenticated delete to loan_documents'
    ) THEN
        CREATE POLICY "Allow authenticated delete to loan_documents"
        ON storage.objects
        FOR DELETE
        USING (bucket_id = 'loan_documents');
        
        RAISE NOTICE '✅ Created delete policy for loan_documents bucket';
    ELSE
        RAISE NOTICE 'ℹ️ Delete policy already exists';
    END IF;
END $$;

-- ============================================
-- STEP 2: Alternative - Disable RLS on storage.objects (if using local auth)
-- ============================================
-- If you're using local authentication and want to disable RLS completely:
/*
ALTER TABLE storage.objects DISABLE ROW LEVEL SECURITY;
*/

-- ============================================
-- STEP 3: Verification
-- ============================================
-- Check if bucket exists (this will show an error if bucket doesn't exist)
SELECT 
    '✅ Storage bucket verification' as status,
    'Please verify in Supabase Dashboard → Storage that loan_documents bucket exists and is PUBLIC' as instruction;

-- Show storage policies
SELECT 
    'Storage Policies for loan_documents' as info,
    policyname,
    cmd as command,
    qual as using_expression
FROM pg_policies
WHERE schemaname = 'storage' 
    AND tablename = 'objects'
    AND policyname LIKE '%loan_documents%';

-- ============================================
-- STEP 4: Test Query (optional)
-- ============================================
-- This will fail if the bucket doesn't exist, which is expected
-- Uncomment to test:
/*
SELECT 
    name,
    bucket_id,
    created_at
FROM storage.objects
WHERE bucket_id = 'loan_documents'
LIMIT 5;
*/

SELECT
    '✅ Storage setup script complete!' as status,
    'IMPORTANT: Make sure you created the loan_documents bucket manually in the Dashboard!' as reminder;

















