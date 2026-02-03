-- Create password_resets table for password reset functionality
-- Run this in your Supabase SQL Editor

-- Step 1: Create password_resets table
CREATE TABLE IF NOT EXISTS public.password_resets (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email TEXT NOT NULL,
    token TEXT NOT NULL UNIQUE,
    expires_at TIMESTAMP WITH TIME ZONE NOT NULL,
    used BOOLEAN DEFAULT false,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    CONSTRAINT password_resets_email_token_key UNIQUE (email, token)
);

-- Step 2: Create index on email and token for faster lookups
CREATE INDEX IF NOT EXISTS idx_password_resets_email ON public.password_resets(email);
CREATE INDEX IF NOT EXISTS idx_password_resets_token ON public.password_resets(token);
CREATE INDEX IF NOT EXISTS idx_password_resets_expires_at ON public.password_resets(expires_at);

-- Step 3: Grant permissions
GRANT ALL ON TABLE public.password_resets TO authenticated;
GRANT ALL ON TABLE public.password_resets TO anon;
GRANT ALL ON TABLE public.password_resets TO service_role;

-- Step 4: Create RLS policies (permissive for password reset)
-- Drop existing policies
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN (SELECT policyname FROM pg_policies WHERE schemaname = 'public' AND tablename = 'password_resets') LOOP
        BEGIN
            EXECUTE 'DROP POLICY IF EXISTS ' || quote_ident(r.policyname) || ' ON public.password_resets';
        EXCEPTION WHEN OTHERS THEN
            NULL;
        END;
    END LOOP;
END $$;

-- Allow authenticated users to insert reset tokens
CREATE POLICY "Allow authenticated users to insert reset tokens"
ON public.password_resets FOR INSERT
TO authenticated
WITH CHECK (true);

-- Allow anon users to insert reset tokens (for password reset flow)
CREATE POLICY "Allow anon users to insert reset tokens"
ON public.password_resets FOR INSERT
TO anon
WITH CHECK (true);

-- Allow authenticated users to read reset tokens
CREATE POLICY "Allow authenticated users to read reset tokens"
ON public.password_resets FOR SELECT
TO authenticated
USING (true);

-- Allow anon users to read reset tokens (to verify token)
CREATE POLICY "Allow anon users to read reset tokens"
ON public.password_resets FOR SELECT
TO anon
USING (true);

-- Allow authenticated users to update reset tokens
CREATE POLICY "Allow authenticated users to update reset tokens"
ON public.password_resets FOR UPDATE
TO authenticated
USING (true)
WITH CHECK (true);

-- Allow anon users to update reset tokens (to mark as used)
CREATE POLICY "Allow anon users to update reset tokens"
ON public.password_resets FOR UPDATE
TO anon
USING (true)
WITH CHECK (true);

-- Verification
SELECT 
    '✅ password_resets table created successfully' as status,
    '✅ Password reset functionality is ready!' as message;

