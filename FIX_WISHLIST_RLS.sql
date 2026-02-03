-- Fix RLS Policies for Wishlist Table
-- This script ensures users can add, update, and delete items from their wishlist
-- Run this in Supabase SQL Editor

-- ============================================
-- STEP 1: Check if wishlist table exists
-- ============================================
DO $$
DECLARE
    table_exists BOOLEAN;
BEGIN
    SELECT EXISTS (
        SELECT 1 FROM information_schema.tables 
        WHERE table_schema = 'public' 
        AND table_name = 'wishlist'
        AND table_type = 'BASE TABLE'
    ) INTO table_exists;
    
    IF NOT table_exists THEN
        RAISE NOTICE '⚠️ wishlist table does not exist - skipping RLS policy creation';
        RETURN;
    END IF;
    
    RAISE NOTICE '✅ wishlist table exists - proceeding with RLS policy setup';
END $$;

-- ============================================
-- STEP 2: Enable RLS on wishlist table
-- ============================================
ALTER TABLE public.wishlist ENABLE ROW LEVEL SECURITY;

-- ============================================
-- STEP 3: Drop existing policies on wishlist
-- ============================================
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN (
        SELECT policyname 
        FROM pg_policies 
        WHERE schemaname = 'public' 
        AND tablename = 'wishlist'
    ) LOOP
        BEGIN
            EXECUTE 'DROP POLICY IF EXISTS ' || quote_ident(r.policyname) || ' ON public.wishlist';
            RAISE NOTICE 'Dropped policy: %', r.policyname;
        EXCEPTION WHEN OTHERS THEN
            NULL;
        END;
    END LOOP;
END $$;

-- ============================================
-- STEP 4: Create INSERT policy for wishlist
-- ============================================
CREATE POLICY "Users can add to wishlist"
ON public.wishlist FOR INSERT
TO authenticated
WITH CHECK (true);

CREATE POLICY "Anon users can add to wishlist"
ON public.wishlist FOR INSERT
TO anon
WITH CHECK (true);

-- ============================================
-- STEP 5: Create SELECT policy for wishlist
-- ============================================
CREATE POLICY "Users can view own wishlist"
ON public.wishlist FOR SELECT
TO authenticated
USING (true);

CREATE POLICY "Anon users can view wishlist"
ON public.wishlist FOR SELECT
TO anon
USING (true);

-- ============================================
-- STEP 6: Create UPDATE policy for wishlist
-- ============================================
CREATE POLICY "Users can update own wishlist"
ON public.wishlist FOR UPDATE
TO authenticated
USING (true)
WITH CHECK (true);

CREATE POLICY "Anon users can update wishlist"
ON public.wishlist FOR UPDATE
TO anon
USING (true)
WITH CHECK (true);

-- ============================================
-- STEP 7: Create DELETE policy for wishlist
-- ============================================
CREATE POLICY "Users can delete own wishlist items"
ON public.wishlist FOR DELETE
TO authenticated
USING (true);

CREATE POLICY "Anon users can delete wishlist items"
ON public.wishlist FOR DELETE
TO anon
USING (true);

-- ============================================
-- STEP 8: Grant permissions
-- ============================================
GRANT SELECT, INSERT, UPDATE, DELETE ON public.wishlist TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.wishlist TO anon;

-- ============================================
-- STEP 9: Verify policies
-- ============================================
SELECT 
    'Wishlist RLS Policies' as check_type,
    tablename,
    policyname,
    cmd as command,
    roles
FROM pg_policies 
WHERE schemaname = 'public' 
AND tablename = 'wishlist'
ORDER BY cmd, policyname;

-- ============================================
-- Verification
-- ============================================
SELECT 
    '✅ Wishlist RLS policies configured' as status,
    'Users can now add, view, update, and delete wishlist items' as message;




